-- =============================================================================
-- Turla — migration 18: dış müşteri (panelden açılan MUS- hesabı) uygulamadan bilet alamaz
--
-- Dış müşteriyi firma belirli bir tarihe kendisi ekler (panel: admin_issue_ticket,
-- source = 'panel'). Bu hesap mobilde sadece "Turum" ve "Profil"i görür; kural
-- arayüzde kalmasın diye sunucuda da uygulanır: firmaya bağlı (company_id dolu)
-- bir müşteri adına source = 'app' bilet yazılamaz. book_ticket aynı işlemde
-- koltuğu düşürdüğü için hata tüm işlemi geri alır.
-- =============================================================================

create or replace function public.tickets_block_company_customer_app_booking()
returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  if new.source = 'app' and exists (
    select 1 from public.profiles p
    where p.id = new.user_id and p.company_id is not null
  ) then
    raise exception 'company_customer_cannot_book';
  end if;
  return new;
end;
$$;

revoke execute on function public.tickets_block_company_customer_app_booking()
  from public, anon, authenticated;

create trigger tickets_block_company_customer_app_booking
  before insert on public.tickets
  for each row execute function public.tickets_block_company_customer_app_booking();
