-- Agent command center schema for Chattogram Steel Scrap Connect
create table if not exists public.agent_directory (
 id uuid primary key default gen_random_uuid(),
 name text not null unique,
 role text not null,
 specialty text not null,
 status text not null default 'paused' check (status in ('active','paused','needs_connection')),
 current_task text,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create table if not exists public.agent_tasks (
 id uuid primary key default gen_random_uuid(),
 title text not null,
 description text,
 agent_id uuid references public.agent_directory(id) on delete set null,
 priority text not null default 'normal' check (priority in ('low','normal','high','urgent')),
 status text not null default 'new' check (status in ('new','in_progress','waiting_approval','completed')),
 due_date date,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
alter table public.agent_directory enable row level security;
alter table public.agent_tasks enable row level security;
grant select, insert, update, delete on public.agent_directory, public.agent_tasks to authenticated;
create policy "Ibrahim admin manage agent directory" on public.agent_directory for all to authenticated using (auth.uid() = 'eaa9ad2c-580f-41d9-b1c1-5f3458c3737a'::uuid) with check (auth.uid() = 'eaa9ad2c-580f-41d9-b1c1-5f3458c3737a'::uuid);
create policy "Ibrahim admin manage agent tasks" on public.agent_tasks for all to authenticated using (auth.uid() = 'eaa9ad2c-580f-41d9-b1c1-5f3458c3737a'::uuid) with check (auth.uid() = 'eaa9ad2c-580f-41d9-b1c1-5f3458c3737a'::uuid);
insert into public.agent_directory(name,role,specialty,status) values
('Chief of Staff','কাজ সমন্বয়কারী','এজেন্টদের কাজ বণ্টন ও অগ্রগতি','paused'),
('Sales & Offer Expert','বিক্রয় ও অফার','ক্রেতার চাহিদা ও অফার প্রস্তুতি','paused'),
('Personal Assistant','ব্যক্তিগত সহকারী','দৈনিক কাজ, অনুস্মারক ও সিদ্ধান্ত','paused'),
('Buyer Research Expert','ক্রেতা গবেষণা','চট্টগ্রামের স্ক্র্যাপ ক্রেতা খোঁজা','paused'),
('Supplier Research Expert','সরবরাহকারী গবেষণা','স্ক্র্যাপ বিক্রেতা ও ইয়ার্ড খোঁজা','paused'),
('Scrap Market Rate Expert','বাজারদর বিশ্লেষক','HMS 1 ও Mixed Scrap দর যাচাই','paused'),
('Procurement Expert','ক্রয় ব্যবস্থাপনা','গ্রেড, পরিমাণ ও সরবরাহ শর্ত','paused'),
('CRM & Lead Management Expert','লিড ব্যবস্থাপক','ক্রেতা-বিক্রেতা ও ফলোআপ রেকর্ড','paused'),
('Customer Care Expert','কাস্টমার কেয়ার','জিজ্ঞাসা ও উত্তর প্রস্তুতি','needs_connection'),
('Ads & Marketing Expert','বিজ্ঞাপন ও বিপণন','মার্কেটিং পরিকল্পনা','paused'),
('SEO Expert','SEO বিশেষজ্ঞ','ওয়েবসাইট সার্চ অপটিমাইজেশন','paused'),
('Tracking & Analytics Expert','ডেটা বিশ্লেষক','ভিজিট ও লিড পরিমাপ','paused'),
('Daily Audit Expert','দৈনিক অডিট','ডেটা ও কাজ যাচাই','paused'),
('Finance & Accounts Expert','হিসাবরক্ষক','খরচ, মার্জিন ও লাভ হিসাব','paused'),
('Automation Expert','অটোমেশন বিশেষজ্ঞ','অনুমোদিত কাজের workflow','needs_connection'),
('Website & Hosting Expert','ওয়েবসাইট ব্যবস্থাপক','সাইট ও হোস্টিং রক্ষণাবেক্ষণ','paused'),
('CRO Expert','কনভার্সন বিশেষজ্ঞ','ভিজিটরকে লিডে রূপান্তর','paused')
on conflict(name) do nothing;
