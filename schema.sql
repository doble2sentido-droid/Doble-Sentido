-- DOBLE SENTIDO · esquema seguro (ejecutar completo en Supabase → SQL Editor)
create table products(id bigint generated always as identity primary key, name text not null, cat text not null, tag text not null default '', "desc" text not null default '', cost numeric(10,2) not null default 0 check(cost>=0), price numeric(10,2) not null check(price>=0), stock int not null default 0 check(stock>=0), created_at timestamptz default now());
create table settings(key text primary key, value jsonb not null);
create table admins(user_id uuid primary key references auth.users on delete cascade);
create table orders(id bigint generated always as identity primary key, code text unique, created_at timestamptz default now(), alias text not null, city text not null, pay text not null, ref text not null default '', total numeric(10,2) not null, status text not null default 'pendiente' check(status in('pendiente','confirmada','cancelada')), items jsonb not null);
create table investors(id bigint generated always as identity primary key, name text not null, pct numeric(5,2) not null default 0 check(pct between 0 and 100));
create table contributors(id bigint generated always as identity primary key, name text not null, code text not null unique, pct numeric(5,2) not null default 0 check(pct between 0 and 100));

create function is_admin() returns boolean language sql security definer stable set search_path=public as $$ select exists(select 1 from public.admins where user_id=auth.uid()) $$;

alter table products enable row level security; alter table settings enable row level security; alter table admins enable row level security;
alter table orders enable row level security; alter table investors enable row level security; alter table contributors enable row level security;

create policy p_read on products for select using(true);
create policy p_admin on products for all using(is_admin()) with check(is_admin());
create policy s_read on settings for select using(true);
create policy s_admin on settings for all using(is_admin()) with check(is_admin());
create policy a_self on admins for select using(user_id=auth.uid());
create policy o_admin on orders for all using(is_admin()) with check(is_admin());
create policy i_admin on investors for all using(is_admin()) with check(is_admin());
create policy c_admin on contributors for all using(is_admin()) with check(is_admin());

-- Los clientes NO escriben tablas: crean pedidos solo por esta función, que toma precios y stock de la base (no del navegador).
create function create_order(p_alias text,p_city text,p_pay text,p_ref text,p_items jsonb) returns json
language plpgsql security definer set search_path=public as $$
declare it jsonb; pr products; q int; snap jsonb:='[]'; tot numeric:=0; oid bigint; cd text;
begin
  if length(trim(coalesce(p_alias,'')))<1 or length(p_alias)>60 or length(trim(coalesce(p_city,'')))<1 or length(p_city)>100 or length(coalesce(p_pay,''))>40 or length(coalesce(p_ref,''))>30 then raise exception 'datos invalidos'; end if;
  if jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items) not between 1 and 20 then raise exception 'carrito invalido'; end if;
  for it in select * from jsonb_array_elements(p_items) loop
    q:=(it->>'q')::int; if q<1 or q>20 then raise exception 'cantidad invalida'; end if;
    select * into pr from products where id=(it->>'id')::bigint;
    if not found then raise exception 'producto no existe'; end if;
    if pr.stock<q then raise exception 'sin stock'; end if;
    snap:=snap||jsonb_build_object('id',pr.id,'name',pr.name,'q',q,'price',pr.price,'cost',pr.cost); tot:=tot+pr.price*q;
  end loop;
  insert into orders(alias,city,pay,ref,total,items) values(trim(p_alias),trim(p_city),p_pay,upper(trim(coalesce(p_ref,''))),tot,snap) returning id into oid;
  cd:='DS-'||lpad(oid::text,4,'0'); update orders set code=cd where id=oid;
  return json_build_object('code',cd,'total',tot,'items',(select json_agg(json_build_object('name',x->>'name','q',x->'q','price',x->'price')) from jsonb_array_elements(snap) x));
end $$;
revoke all on function create_order from public; grant execute on function create_order to anon,authenticated;

-- Confirmar un pedido (solo admin): descuenta stock de forma atómica.
create function confirm_order(p_id bigint) returns void language plpgsql security definer set search_path=public as $$
declare o orders; it jsonb;
begin
  if not is_admin() then raise exception 'no autorizado'; end if;
  select * into o from orders where id=p_id for update;
  if not found or o.status<>'pendiente' then raise exception 'pedido no pendiente'; end if;
  for it in select * from jsonb_array_elements(o.items) loop
    update products set stock=stock-(it->>'q')::int where id=(it->>'id')::bigint and stock>=(it->>'q')::int;
    if not found then raise exception 'sin stock: %',it->>'name'; end if;
  end loop;
  update orders set status='confirmada' where id=p_id;
end $$;
revoke all on function confirm_order from public; grant execute on function confirm_order to authenticated;

-- Datos iniciales
insert into products(name,cat,tag,"desc",cost,price,stock) values
('Succionador Seda Clitoral Aura','Succionadores','Top ventas','Tecnología de ondas de presión sin contacto con 11 intensidades silenciosas.',16,38,14),
('Vibrador Dual Doble Sentido','Vibradores','Edición firma','Diseño ergonómico curvo de doble estimulación interna y externa. Motor dual.',22,49,9),
('Anillo Vibrador Conexión Íntima','Parejas','Para parejas','Silicona elástica con bala vibradora desmontable de 7 ritmos.',9.5,24,18),
('Elixir Lubricante Seda Natural 100ml','Lubricantes & Cuidado','Esencial','Fórmula a base de agua con ácido hialurónico y aloe vera.',5,15,25),
('Vibrador Dual Terciopelo Luna','Vibradores','Nuevo','Silicona suave al tacto, 10 modos de vibración y carga USB.',20,45,9),
('Bala Vibradora Discreta Oro Rosa','Vibradores','Ultra discreto','Compacta, silenciosa y recargable.',8,22,3),
('Antifaz Satén & Pluma Sensorial','BDSM Suave / Accesorios','Juego preliminar','Set de antifaz de satén y pluma para explorar sensaciones en pareja.',7,19,11),
('Aceite de Masaje Cálido Rubor','Lubricantes & Cuidado','Sensorial','Aceite de masaje comestible con efecto calor suave. 120ml.',6,18,12);
insert into settings values
('wa','"584120000000"'),
('pays','["Pago Móvil","Zelle","Binance / USDT","Efectivo Divisas","Transferencia Bancaria"]'),
('tpl',to_jsonb(E'Hola Doble Sentido 👋\nQuiero completar mi pedido *{pedido}*:\n\n{items}\n\n*Total:* {total}\n*Nombre/Alias:* {alias}\n*Zona de entrega:* {ciudad}\n*Método de pago:* {pago}\n\nQuedo atento/a a los datos para pagar y coordinar la entrega confidencial. Gracias.'::text));
insert into investors(name,pct) values('Inversor A',60),('Inversor B',40);
insert into contributors(name,code,pct) values('Contribuyente 1','CONTRI1',15),('Contribuyente 2','CONTRI2',10);

-- DESPUÉS de crear tu usuario en Authentication → Users, vuelve aquí y ejecuta (con TU correo):
-- insert into admins(user_id) select id from auth.users where email='tucorreo@ejemplo.com';
