-- ═══════════════════════════════════════════════════════════════
-- 8️⃣ إصلاح التسجيل الحيّ + المصدر + قراءة التقرير  (GMT — 2026-08-03)
-- شغّله بـ Supabase → SQL Editor بعد الملفات 1..4.  آمن للتكرار، لا يحذف بيانات.
-- ═══════════════════════════════════════════════════════════════
--
-- سبب حاسم (مثبَت بفحص gmt-core.js): التسجيل الحيّ 24/7 يكتب على
-- gmt_telemetry صفّاً فيه ~15 عموداً (severity, page_id, user_name, branch,
-- role, err_type, count, device, training...) بينما الجدول مُعرّف بأعمدة قليلة
-- → الإدخال كان يفشل والأخطاء تُرمى بصمت. هذا يضيف كل الأعمدة الناقصة
-- فيعمل التسجيل فعلياً، ويضيف عمود «المصدر» (استخدام/فحص).
-- ═══════════════════════════════════════════════════════════════

-- (1) كل الأعمدة التي يكتبها الكود فعلياً على gmt_telemetry
alter table gmt_telemetry add column if not exists kind        text;
alter table gmt_telemetry add column if not exists severity    text;
alter table gmt_telemetry add column if not exists page        text;
alter table gmt_telemetry add column if not exists page_id     text;
alter table gmt_telemetry add column if not exists user_name   text;
alter table gmt_telemetry add column if not exists branch      text;
alter table gmt_telemetry add column if not exists role        text;
alter table gmt_telemetry add column if not exists session_id  text;
alter table gmt_telemetry add column if not exists err_type    text;
alter table gmt_telemetry add column if not exists message     text;
alter table gmt_telemetry add column if not exists detail      jsonb;
alter table gmt_telemetry add column if not exists url         text;
alter table gmt_telemetry add column if not exists device      text;
alter table gmt_telemetry add column if not exists count       integer default 1;
alter table gmt_telemetry add column if not exists training    boolean default false;
alter table gmt_telemetry add column if not exists event_type  text;
-- عمود المصدر: usage = استخدام حقيقي، check = أثناء الفحص
alter table gmt_telemetry add column if not exists source      text default 'usage';
alter table gmt_telemetry add column if not exists created_at  timestamptz default now();

create index if not exists ix_telem_created on gmt_telemetry (created_at desc);
create index if not exists ix_telem_source  on gmt_telemetry (source);
create index if not exists ix_telem_sev     on gmt_telemetry (severity);

-- نفس عمود المصدر على error_log (لسجلّات البوتات)
alter table error_log add column if not exists source text default 'usage';
create index if not exists ix_errlog_source on error_log (source);

-- (2) قراءة التقرير الأسبوعي بمفتاح anon
--     التقرير صفحة ثابتة تقرأ بـanon (نفس منظومة بقية الصفحات المفتوحة).
--     سياسة القراءة الحالية للمُصادَق فقط → نفتحها للـanon حتى يعمل التقرير.
--     (متسق مع بقية النظام الذي يقرأ/يكتب بيانات العمل بـanon.)
drop policy if exists telemetry_read_anon on gmt_telemetry;
create policy telemetry_read_anon on gmt_telemetry for select to anon using (true);

drop policy if exists errlog_read_anon on error_log;
create policy errlog_read_anon on error_log for select to anon using (true);
