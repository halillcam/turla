-- =============================================================================
-- Turla — migration 17: şoför bilgisi ayrı tabloda (son düzlük güvenlik denetimi)
--
-- Sorun: tour_departures herkese (anon dahil) okunur; driver_name ve driver_phone
-- sütunları da açıktı. Sütun yetkisi rol bazlıdır, satır bazlı değil: firma
-- yöneticisi okuyabiliyorsa her giriş yapmış kullanıcı da okuyabilirdi.
--
-- Çözüm: şoför adı ve telefonu departure_drivers tablosuna taşınır. Okuyabilenler:
--   - tarihi yöneten firma yöneticisi / super admin (can_manage_departure),
--   - o tarihin rehberi (is_departure_guide),
--   - o tarihte QR'ı okutulmuş yolcu (is_checked_in_participant).
-- Bileti olup henüz okutulmamış yolcu ve misafir göremez. Yazma sadece firma.
-- Plaka tour_departures'ta kalır (yolcu otobüsü bulmak için kalkıştan önce görür).
-- =============================================================================

create table public.departure_drivers (
  departure_id uuid primary key references public.tour_departures (id) on delete cascade,
  driver_name  text check (driver_name is null or char_length(driver_name) <= 100),
  driver_phone text check (driver_phone is null or char_length(driver_phone) <= 30),
  updated_at   timestamptz not null default now()
);

create trigger departure_drivers_updated_at before update on public.departure_drivers
  for each row execute function public.set_updated_at();

insert into public.departure_drivers (departure_id, driver_name, driver_phone)
select id, driver_name, driver_phone
from public.tour_departures
where driver_name is not null or driver_phone is not null;

alter table public.departure_drivers enable row level security;

create policy departure_drivers_read on public.departure_drivers
  for select using (
    public.can_manage_departure(departure_id)
    or public.is_departure_guide(departure_id)
    or public.is_checked_in_participant(departure_id)
  );

create policy departure_drivers_insert on public.departure_drivers
  for insert with check (public.can_manage_departure(departure_id));

create policy departure_drivers_update on public.departure_drivers
  for update using (public.can_manage_departure(departure_id))
  with check (public.can_manage_departure(departure_id));

create policy departure_drivers_delete on public.departure_drivers
  for delete using (public.can_manage_departure(departure_id));

-- Misafire hiçbir yetki yok; giriş yapmış kullanıcı sadece politikaların izin verdiğini görür.
revoke all on public.departure_drivers from anon, authenticated;
grant select, delete on public.departure_drivers to authenticated;
grant insert (departure_id, driver_name, driver_phone) on public.departure_drivers to authenticated;
-- departure_id: panel upsert (on conflict do update) bu sütunu da SET eder; politika yine korur.
grant update (departure_id, driver_name, driver_phone) on public.departure_drivers to authenticated;

-- ─── Rehber ana ekranı: şoför bilgisi yeni tablodan ─────────────────────────

create or replace function public.guide_departures()
returns table (
  id uuid,
  tour_id uuid,
  tour_title text,
  company_name text,
  departure_at timestamptz,
  status public.departure_status,
  capacity integer,
  bus_plate text,
  driver_name text,
  driver_phone text,
  ticket_count integer,
  checked_in_count integer,
  last_request_status public.completion_status
)
language sql stable security definer set search_path = ''
as $$
  select d.id, d.tour_id, t.title, c.name, d.departure_at, d.status, d.capacity,
         d.bus_plate, dr.driver_name, dr.driver_phone,
         (select count(*)::int from public.tickets k
          where k.departure_id = d.id and k.status <> 'cancelled'),
         (select count(*)::int from public.tickets k
          where k.departure_id = d.id and k.status in ('checked_in', 'completed')),
         (select r.status from public.completion_requests r
          where r.departure_id = d.id order by r.created_at desc limit 1)
  from public.tour_departures d
  join public.tours t on t.id = d.tour_id
  join public.companies c on c.id = d.company_id
  left join public.departure_drivers dr on dr.departure_id = d.id
  where public.current_user_role() = 'guide'
    and d.guide_id = auth.uid()
    and (d.status in ('scheduled', 'finish_requested')
         or (d.status = 'completed' and d.departure_at > now() - interval '2 days'))
  order by d.departure_at;
$$;

revoke execute on function public.guide_departures() from public, anon;
grant execute on function public.guide_departures() to authenticated;

-- ─── Müşterinin aktif tur ekranı: şoför sadece QR okutulduysa ───────────────

create or replace function public.participant_departure_info(p_departure_id uuid)
returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_ticket public.tickets;
  v_result jsonb;
begin
  select * into v_ticket from public.tickets t
  where t.departure_id = p_departure_id and t.user_id = auth.uid()
    and t.status in ('paid', 'checked_in')
  order by t.created_at desc limit 1;
  if v_ticket.id is null then
    raise exception 'not_allowed';
  end if;

  select jsonb_build_object(
    'departure_id', d.id,
    'tour_id', t.id,
    'tour_title', t.title,
    'departure_at', d.departure_at,
    'status', d.status,
    'ticket_status', v_ticket.status,
    'bus_plate', d.bus_plate,
    'driver_name', case when v_ticket.status = 'checked_in' then dr.driver_name end,
    'driver_phone', case when v_ticket.status = 'checked_in' then dr.driver_phone end,
    'company_name', c.name,
    'company_phone', c.phone,
    'guide_name', nullif(g.full_name, ''),
    'guide_phone', g.phone,
    'chat_open', d.status = 'scheduled' and v_ticket.status = 'checked_in',
    'program', coalesce((
      select jsonb_agg(jsonb_build_object('day_no', p.day_no, 'title', p.title, 'activities', p.activities)
                       order by p.sort_order, p.day_no)
      from public.tour_program_days p where p.tour_id = t.id), '[]'::jsonb),
    'last_announcement', (
      select jsonb_build_object('body', a.body, 'created_at', a.created_at)
      from public.announcements a
      where a.departure_id = d.id and v_ticket.status = 'checked_in'
      order by a.created_at desc limit 1)
  ) into v_result
  from public.tour_departures d
  join public.tours t on t.id = d.tour_id
  join public.companies c on c.id = d.company_id
  left join public.profiles g on g.id = d.guide_id and g.is_active
  left join public.departure_drivers dr on dr.departure_id = d.id
  where d.id = p_departure_id and d.status in ('scheduled', 'finish_requested');

  if v_result is null then
    raise exception 'departure_not_active';
  end if;
  return v_result;
end;
$$;

revoke execute on function public.participant_departure_info(uuid) from public, anon;
grant execute on function public.participant_departure_info(uuid) to authenticated;

-- ─── Eski sütunlar kalkar (sütun yetkileri de onlarla birlikte gider) ───────

alter table public.tour_departures drop column driver_name, drop column driver_phone;
