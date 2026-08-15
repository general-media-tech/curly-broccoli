-- ═══════════════════════════════════════════════════════════════════════════
-- 🔟 دوال المخزون الموحّدة  ·  مصدر حقيقة واحد لخصم/زيادة كمية الفرع
-- أُنشئ 2026-08-03 (جلسة التصليح)
-- ─────────────────────────────────────────────────────────────────────────
-- المشكلة التي يحلّها:
--   • «نقطة البيع» و«أدمن نقاط البيع» تناديان  increment_branch_stock / decrement_branch_stock
--     وهما **لم تكونا معرّفتين بأي SQL** (المُعرّف سابقاً: add_branch_stock / deduct_branch_stock).
--   • الملف المُشار إليه بالكود  GMT_POS_FIXES.sql  **غير موجود بالحزمة إطلاقاً**.
--   • النتيجة: نداء RPC يفشل دائماً ⇒ الخصم يسقط لطريقة «قراءة ثم كتابة» غير ذرّية
--     ⇒ بيعتان متزامنتان لنفس المنتج بنفس الفرع قد **تُضيّعان كمية مباعة بصمت**.
--
-- التصميم (يصلح الأربعة دفعةً دون تعديل أي جافاسكربت):
--   • increment_branch_stock / decrement_branch_stock = **المصدر الحقيقي**، تُرجعان
--     «الكمية الجديدة» (رقماً) تماماً كما تتوقّعه نقطة البيع وأدمن نقاط البيع.
--   • decrement ذرّية مع **قفل صف (FOR UPDATE)** ⇒ لا تسابق، وترفض إن لم تكفِ الكمية.
--   • add_branch_stock / deduct_branch_stock تبقيان **للتوافق**: add=increment (رقم)،
--     و deduct يُرجع boolean كما يعتمده «الجرد» (data===false ⇒ الكمية لم تكفِ).
--   • تحقّق اسم عمود الفرع بنمط آمن ⇒ **إغلاق ثغرة حقن SQL** لم تكن مغطّاة سابقاً.
--
-- الترتيب: شغّله بعد 1️⃣ (يستبدل تعريفات add/deduct القديمة بنُسخ موحّدة وأأمن).
-- آمن لإعادة التشغيل (idempotent): كله CREATE OR REPLACE.
-- ═══════════════════════════════════════════════════════════════════════════

-- ── دالة داخلية: تطبّق تغييراً ذرّياً على عمود فرع واحد وتُرجع القيمة الجديدة ──
create or replace function _gmt_apply_branch_stock(
  p_product_id text,
  p_branch_key text,
  p_delta      numeric
) returns numeric
language plpgsql security definer as $gmt$
declare v_new numeric;
begin
  -- حماية: عمود الفرع يجب أن يكون معرّفاً آمناً (يمنع حقن SQL عبر اسم العمود)
  if p_branch_key !~ '^[a-z_][a-z0-9_]*$' then
    raise exception 'مفتاح فرع غير صالح: %', p_branch_key;
  end if;
  execute format(
    'update products set %I = coalesce(%I,0) + $1 where id::text = $2 returning %I',
    p_branch_key, p_branch_key, p_branch_key
  ) into v_new using p_delta, p_product_id;
  if v_new is null then
    raise exception 'المنتج % غير موجود', p_product_id;
  end if;
  return v_new;
end;
$gmt$;

-- ── زيادة كمية فرع (استلام/إرجاع) — تُرجع الكمية الجديدة ──
create or replace function increment_branch_stock(
  p_product_id text,
  p_branch_key text,
  p_qty        numeric
) returns numeric
language plpgsql security definer as $gmt$
begin
  return _gmt_apply_branch_stock(p_product_id, p_branch_key, abs(coalesce(p_qty, 0)));
end;
$gmt$;

-- ── خصم كمية فرع (بيع/تحويل) — ذرّية مع قفل، ترفض عند عدم الكفاية، تُرجع الكمية الجديدة ──
create or replace function decrement_branch_stock(
  p_product_id text,
  p_branch_key text,
  p_qty        numeric
) returns numeric
language plpgsql security definer as $gmt$
declare
  v_cur numeric;
  v_qty numeric := abs(coalesce(p_qty, 0));
begin
  if p_branch_key !~ '^[a-z_][a-z0-9_]*$' then
    raise exception 'مفتاح فرع غير صالح: %', p_branch_key;
  end if;
  -- قفل الصف حتى نهاية العملية ⇒ يمنع تسابق بيعتين متزامنتين
  execute format('select coalesce(%I,0) from products where id::text = $1 for update', p_branch_key)
    into v_cur using p_product_id;
  if v_cur is null then
    raise exception 'المنتج % غير موجود', p_product_id;
  end if;
  if v_cur < v_qty then
    raise exception 'insufficient_stock: المتوفّر % والمطلوب %', v_cur, v_qty using errcode = 'P0001';
  end if;
  return _gmt_apply_branch_stock(p_product_id, p_branch_key, -v_qty);
end;
$gmt$;

-- ── توافق: add_branch_stock = increment (يُرجع رقماً كما كان) ──
create or replace function add_branch_stock(
  p_product_id text,
  p_branch_key text,
  p_qty        numeric
) returns numeric
language plpgsql security definer as $gmt$
begin
  return increment_branch_stock(p_product_id, p_branch_key, p_qty);
end;
$gmt$;

-- ── توافق: deduct_branch_stock = غلاف يُرجع boolean (يعتمده «الجرد») ──
create or replace function deduct_branch_stock(
  p_product_id text,
  p_branch_key text,
  p_qty        numeric
) returns boolean
language plpgsql security definer as $gmt$
begin
  perform decrement_branch_stock(p_product_id, p_branch_key, p_qty);
  return true;
exception when others then
  -- كمية غير كافية أو منتج غير موجود ⇒ false (كما يتوقّع «الجرد»: data===false)
  return false;
end;
$gmt$;

-- ── منح التنفيذ (كبقية دوال النظام: anon + authenticated) ──
grant execute on function _gmt_apply_branch_stock(text, text, numeric) to anon, authenticated;
grant execute on function increment_branch_stock(text, text, numeric)  to anon, authenticated;
grant execute on function decrement_branch_stock(text, text, numeric)  to anon, authenticated;
grant execute on function add_branch_stock(text, text, numeric)        to anon, authenticated;
grant execute on function deduct_branch_stock(text, text, numeric)     to anon, authenticated;

-- ═══════════════════════════════════════════════════════════════════════════
-- تحقّق سريع بعد التشغيل (اختياري):
--   select decrement_branch_stock('<معرّف منتج>', 'haleb', 1);  -- يجب أن يُرجع الكمية الجديدة
--   select deduct_branch_stock('<معرّف منتج>', 'haleb', 999999); -- يجب أن يُرجع false (لا تكفي)
-- ═══════════════════════════════════════════════════════════════════════════
