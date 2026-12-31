-- Applied to Supabase project rpvwdlmexlnfwabmpfji on 2026-12-31.
-- Business role separation, strict verified lead matching, and all-in finance floor.

alter table public.private_leads
  add column if not exists business_type text,
  add column if not exists specification text,
  add column if not exists verified_at timestamptz,
  add column if not exists verification_note text;
alter table public.private_leads drop constraint if exists private_leads_business_type_check;
alter table public.private_leads add constraint private_leads_business_type_check check (
 business_type is null or
 (role='supplier' and business_type in ('shipyard','ship_recycling_yard','local_scrap_yard','scrap_dealer')) or
 (role='buyer' and business_type in ('steel_mill','re_rolling_mill'))
);
alter table public.members drop constraint if exists members_role_check;
alter table public.members add constraint members_role_check check(role in ('buyer','supplier'));

create or replace function public.enforce_listing_member_role()
returns trigger language plpgsql security invoker set search_path=public,pg_temp as $$
declare member_role text;
begin
 if new.member_id is null then return new; end if;
 select role into member_role from public.members where id=new.member_id;
 if member_role is null then raise exception 'Listing must reference an existing buyer or supplier member'; end if;
 if (member_role='buyer' and new.type<>'buy') or (member_role='supplier' and new.type<>'sell') then
  raise exception 'Listing direction does not match member role';
 end if;
 return new;
end; $$;
drop trigger if exists listings_enforce_member_role on public.listings;
create trigger listings_enforce_member_role before insert or update of member_id,type on public.listings
for each row execute function public.enforce_listing_member_role();

create index if not exists private_leads_verified_match_idx
on public.private_leads(role,status,scrap_grade,location,quantity_tons) where status='verified';

create or replace function public.find_private_lead_matches()
returns table(buyer_lead_id uuid,supplier_lead_id uuid,scrap_grade text,specification text,
 buyer_quantity_tons numeric,supplier_quantity_tons numeric,location text,match_score integer,match_reason text)
language sql stable security invoker set search_path=public,pg_temp as $$
 select b.id,s.id,b.scrap_grade,b.specification,b.quantity_tons,s.quantity_tons,b.location,100,
 'Verified roles; exact grade, specification and location; supplier quantity covers buyer quantity.'
 from public.private_leads b join public.private_leads s
 on b.id<>s.id and b.role='buyer' and s.role='supplier'
 and b.status='verified' and s.status='verified'
 and b.business_type in ('steel_mill','re_rolling_mill')
 and s.business_type in ('shipyard','ship_recycling_yard','local_scrap_yard','scrap_dealer')
 and lower(trim(b.scrap_grade))=lower(trim(s.scrap_grade))
 and nullif(lower(trim(b.specification)),'') is not null
 and lower(trim(b.specification))=lower(trim(s.specification))
 and nullif(lower(trim(b.location)),'') is not null
 and lower(trim(b.location))=lower(trim(s.location))
 and b.quantity_tons is not null and s.quantity_tons is not null and s.quantity_tons>=b.quantity_tons;
$$;
revoke all on function public.find_private_lead_matches() from public,anon;
grant execute on function public.find_private_lead_matches() to authenticated;

alter table public.business_deals
 add column if not exists buyer_lead_id uuid references public.private_leads(id),
 add column if not exists supplier_lead_id uuid references public.private_leads(id),
 add column if not exists purchase_price_bdt_per_kg numeric(14,2),
 add column if not exists sale_price_bdt_per_kg numeric(14,2),
 add column if not exists transport_cost_bdt numeric(14,2) not null default 0,
 add column if not exists loading_unloading_cost_bdt numeric(14,2) not null default 0,
 add column if not exists labour_cost_bdt numeric(14,2) not null default 0,
 add column if not exists weight_loss_cost_bdt numeric(14,2) not null default 0,
 add column if not exists other_costs_bdt numeric(14,2) not null default 0,
 add column if not exists deal_status text not null default 'draft';
alter table public.business_deals
 add column if not exists gross_spread_bdt numeric(16,2) generated always as
 (case when purchase_price_bdt_per_kg is not null and sale_price_bdt_per_kg is not null
 then (sale_price_bdt_per_kg-purchase_price_bdt_per_kg)*quantity_tons*1000 else null end) stored,
 add column if not exists total_costs_bdt numeric(16,2) generated always as
 (transport_cost_bdt+loading_unloading_cost_bdt+labour_cost_bdt+weight_loss_cost_bdt+other_costs_bdt) stored,
 add column if not exists net_profit_bdt numeric(16,2) generated always as
 (case when purchase_price_bdt_per_kg is not null and sale_price_bdt_per_kg is not null
 then (sale_price_bdt_per_kg-purchase_price_bdt_per_kg)*quantity_tons*1000-transport_cost_bdt-loading_unloading_cost_bdt-labour_cost_bdt-weight_loss_cost_bdt-other_costs_bdt else null end) stored,
 add column if not exists net_profit_bdt_per_ton numeric(14,2) generated always as
 (case when purchase_price_bdt_per_kg is not null and sale_price_bdt_per_kg is not null and quantity_tons>0
 then ((sale_price_bdt_per_kg-purchase_price_bdt_per_kg)*quantity_tons*1000-transport_cost_bdt-loading_unloading_cost_bdt-labour_cost_bdt-weight_loss_cost_bdt-other_costs_bdt)/quantity_tons else null end) stored;
alter table public.business_deals drop constraint if exists business_deals_deal_status_check;
alter table public.business_deals add constraint business_deals_deal_status_check check(deal_status in ('draft','completed','cancelled'));
alter table public.business_deals drop constraint if exists business_deals_costs_nonnegative;
alter table public.business_deals add constraint business_deals_costs_nonnegative check(
 transport_cost_bdt>=0 and loading_unloading_cost_bdt>=0 and labour_cost_bdt>=0 and weight_loss_cost_bdt>=0 and other_costs_bdt>=0
);
alter table public.business_deals drop constraint if exists business_deals_profit_floor;
alter table public.business_deals add constraint business_deals_profit_floor check(
 deal_status<>'completed' or (purchase_price_bdt_per_kg is not null and sale_price_bdt_per_kg is not null and net_profit_bdt_per_ton>=800)
);

alter table public.business_deals enable row level security;
alter table public.business_expenses enable row level security;
alter table public.private_lead_matches enable row level security;
drop policy if exists "admin manage business deals" on public.business_deals;
create policy "admin manage business deals" on public.business_deals for all to authenticated
using((select auth.uid())='eaa9ad2c-580f-41d9-b1c1-5f3458c3737a'::uuid)
with check((select auth.uid())='eaa9ad2c-580f-41d9-b1c1-5f3458c3737a'::uuid);
drop policy if exists "admin manage business expenses" on public.business_expenses;
create policy "admin manage business expenses" on public.business_expenses for all to authenticated
using((select auth.uid())='eaa9ad2c-580f-41d9-b1c1-5f3458c3737a'::uuid)
with check((select auth.uid())='eaa9ad2c-580f-41d9-b1c1-5f3458c3737a'::uuid);
drop policy if exists "admin manage private lead matches" on public.private_lead_matches;
create policy "admin manage private lead matches" on public.private_lead_matches for all to authenticated
using((select auth.uid())='eaa9ad2c-580f-41d9-b1c1-5f3458c3737a'::uuid)
with check((select auth.uid())='eaa9ad2c-580f-41d9-b1c1-5f3458c3737a'::uuid);
drop policy if exists "Ibrahim Admin Full Access" on public.private_leads;
create policy "Ibrahim Admin Full Access" on public.private_leads for all to authenticated
using((select auth.uid())='eaa9ad2c-580f-41d9-b1c1-5f3458c3737a'::uuid)
with check((select auth.uid())='eaa9ad2c-580f-41d9-b1c1-5f3458c3737a'::uuid);
