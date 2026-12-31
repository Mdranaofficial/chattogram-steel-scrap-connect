-- Enforce complete verification and match integrity for completed deals.
alter table public.private_leads
 drop constraint if exists private_leads_specification_length,
 add constraint private_leads_specification_length check(specification is null or char_length(specification)<=300),
 drop constraint if exists private_leads_verified_completeness,
 add constraint private_leads_verified_completeness check(status<>'verified' or (
  business_type is not null and specification is not null and char_length(trim(specification))>0
  and quantity_tons is not null and location is not null and char_length(trim(location))>0 and verified_at is not null
 ));
alter table public.business_deals add column if not exists specification text;
create or replace function public.enforce_completed_deal_match()
returns trigger language plpgsql security invoker set search_path=public,pg_temp as $$
declare b public.private_leads%rowtype; s public.private_leads%rowtype;
begin
 if new.deal_status<>'completed' then return new; end if;
 if new.buyer_lead_id is null or new.supplier_lead_id is null then raise exception 'Completed deals must reference a verified mill buyer and verified supplier'; end if;
 select * into b from public.private_leads where id=new.buyer_lead_id;
 select * into s from public.private_leads where id=new.supplier_lead_id;
 if b.id is null or s.id is null or b.role<>'buyer' or b.business_type not in ('steel_mill','re_rolling_mill')
 or s.role<>'supplier' or s.business_type not in ('shipyard','ship_recycling_yard','local_scrap_yard','scrap_dealer')
 or b.status<>'verified' or s.status<>'verified' then raise exception 'Completed deals require verified buyer and supplier roles'; end if;
 if lower(trim(b.scrap_grade))<>lower(trim(s.scrap_grade))
 or lower(trim(coalesce(b.specification,'')))<>lower(trim(coalesce(s.specification,'')))
 or lower(trim(coalesce(b.location,'')))<>lower(trim(coalesce(s.location,'')))
 or b.quantity_tons is null or s.quantity_tons is null
 or new.quantity_tons>b.quantity_tons or new.quantity_tons>s.quantity_tons
 or lower(trim(new.scrap_grade))<>lower(trim(b.scrap_grade))
 or lower(trim(coalesce(new.specification,'')))<>lower(trim(coalesce(b.specification,'')))
 then raise exception 'Completed deal does not satisfy exact grade, specification, location and quantity match'; end if;
 return new;
end; $$;
drop trigger if exists business_deals_enforce_completed_match on public.business_deals;
create trigger business_deals_enforce_completed_match before insert or update of deal_status,buyer_lead_id,supplier_lead_id,scrap_grade,specification,quantity_tons
on public.business_deals for each row execute function public.enforce_completed_deal_match();
create index if not exists business_deals_buyer_lead_idx on public.business_deals(buyer_lead_id);
create index if not exists business_deals_supplier_lead_idx on public.business_deals(supplier_lead_id);
create index if not exists private_lead_matches_supplier_idx on public.private_lead_matches(supplier_lead_id);
