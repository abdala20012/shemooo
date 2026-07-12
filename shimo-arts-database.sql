-- ============================================================
--  شيمو 🧶 — قاعدة البيانات الكاملة (Supabase)
-- ============================================================
--  الطريقة:
--   1) ادخلي Supabase → SQL Editor → New query
--   2) الصقي الملف ده كله
--   3) اضغطي Run
--
--  الملف ده آمن إنك تعيديه أكتر من مرة — مش هيكرّر ولا يكسر حاجة.
--  بيغطي كل اللي لوحة التحكم محتاجاه عشان تضيفي وتمسحي وتعدّلي.
-- ============================================================


-- ============================================================
--  (1) إضافة (extension) توليد المعرّفات الفريدة
-- ============================================================
create extension if not exists pgcrypto;


-- ============================================================
--  (2) جدول الأقسام  (Categories)
--      اللي بيظهر في صفحة الإضافة كقائمة منسدلة
-- ============================================================
create table if not exists public.categories (
  id          uuid primary key default gen_random_uuid(),
  name        text not null,                 -- اسم القسم (مثال: كوش)
  emoji       text default '🧶',             -- الإيموجي اللي بيظهر جنب القسم
  sort_order  int  default 0,                -- ترتيب الظهور
  created_at  timestamptz default now()
);


-- ============================================================
--  (3) جدول المنتجات  (Products)
-- ============================================================
create table if not exists public.products (
  id           uuid primary key default gen_random_uuid(),
  name         text not null,                          -- اسم المنتج
  description  text,                                   -- الوصف
  price        numeric(10,2) not null default 0,       -- السعر
  category_id  uuid references public.categories(id) on delete set null, -- القسم
  image_url    text,                                   -- الصورة الرئيسية (أول صورة)
  images       jsonb default '[]'::jsonb,              -- كل صور المنتج: ["url1","url2"]
  colors       jsonb default '[]'::jsonb,              -- الألوان: [{"name":"وردي","hex":"#F25C8A"}]
  sizes        jsonb default '[]'::jsonb,              -- المقاسات: ["صغير","وسط","كبير"]
  in_stock     boolean default true,                   -- متوفر / خلص من المخزن
  created_at   timestamptz default now()
);

-- لو الجدول كان موجود قبل كده من غير الأعمدة دي، الأسطر دي بتضيفها بأمان
alter table public.products add column if not exists images   jsonb   default '[]'::jsonb;
alter table public.products add column if not exists colors   jsonb   default '[]'::jsonb;
alter table public.products add column if not exists sizes    jsonb   default '[]'::jsonb;
alter table public.products add column if not exists in_stock boolean default true;
alter table public.products add column if not exists image_url text;

-- فهرس عشان البحث بالقسم يبقى أسرع
create index if not exists idx_products_category on public.products(category_id);


-- ============================================================
--  (4) تفعيل الحماية  (Row Level Security)
--      القاعدة: الزباين يشوفوا بس،
--               والمسجّلة دخول (انتي) تضيفي/تعدّلي/تمسحي
-- ============================================================
alter table public.categories enable row level security;
alter table public.products   enable row level security;

-- ---- قراءة عامة (عشان المتجر يظهر لأي حد) ----
drop policy if exists "public read categories" on public.categories;
create policy "public read categories" on public.categories
  for select using (true);

drop policy if exists "public read products" on public.products;
create policy "public read products" on public.products
  for select using (true);

-- ---- الكتابة للمسجّل دخول بس (لوحة التحكم) ----
drop policy if exists "auth write categories" on public.categories;
create policy "auth write categories" on public.categories
  for all using (auth.role() = 'authenticated')
  with check (auth.role() = 'authenticated');

drop policy if exists "auth write products" on public.products;
create policy "auth write products" on public.products
  for all using (auth.role() = 'authenticated')
  with check (auth.role() = 'authenticated');


-- ============================================================
--  (5) التخزين  (Storage) — بكت صور المنتجات
-- ============================================================
insert into storage.buckets (id, name, public)
values ('product-images', 'product-images', true)
on conflict (id) do nothing;

-- الكل يقدر يشوف الصور
drop policy if exists "public read images" on storage.objects;
create policy "public read images" on storage.objects
  for select using (bucket_id = 'product-images');

-- المسجّلة دخول ترفع صور
drop policy if exists "auth upload images" on storage.objects;
create policy "auth upload images" on storage.objects
  for insert to authenticated with check (bucket_id = 'product-images');

-- المسجّلة دخول تعدّل الصور
drop policy if exists "auth update images" on storage.objects;
create policy "auth update images" on storage.objects
  for update to authenticated using (bucket_id = 'product-images');

-- المسجّلة دخول تمسح الصور
drop policy if exists "auth delete images" on storage.objects;
create policy "auth delete images" on storage.objects
  for delete to authenticated using (bucket_id = 'product-images');


-- ============================================================
--  (6) أقسام جاهزة تظهر على طول في المتجر
--      (تقدري تعدّليها أو تمسحيها من لوحة التحكم بعدين)
-- ============================================================
insert into public.categories (name, emoji, sort_order)
select v.name, v.emoji, v.ord
from (values
  ('كوش',              '💒', 1),
  ('صواني خطوبة',      '💍', 2),
  ('ورد أفراح',        '💐', 3),
  ('شنط هاند ميد',     '👜', 4),
  ('جرابات هاند ميد',  '🧦', 5),
  ('هاند ميد',         '🤍', 6)
) as v(name, emoji, ord)
where not exists (
  select 1 from public.categories c where c.name = v.name
);


-- ============================================================
--  تمّت ✅  — الخطوات اللي بعد كده:
--
--  1) اعملي مستخدم للوحة التحكم:
--     Authentication → Users → Add user  (إيميل + باسورد ليكي)
--
--  2) في ملف index.html ظبطي:
--       SUPABASE_URL       = رابط المشروع
--       SUPABASE_ANON_KEY  = مفتاح anon public
--     (تلاقيهم في: Project Settings → API)
--
--  3) افتحي الموقع وبعد الرابط حطّي #admin
--     سجّلي دخول وابدئي ضيفي أقسامك ومنتجاتك 🧶
-- ============================================================
