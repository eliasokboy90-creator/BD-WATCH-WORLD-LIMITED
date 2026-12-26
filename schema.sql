create table admins(user_id uuid primary key references auth.users on delete cascade);
create function is_admin() returns boolean language sql stable security definer set search_path=public as
$$select exists(select 1 from admins where user_id=auth.uid())$$;

create table products(
 id uuid primary key default gen_random_uuid(),
 name text not null, name_bn text, category text, description text, specs text,
 original_price int not null check(original_price>0),
 price int not null check(price>0 and price<=original_price),
 stock int not null default 0 check(stock>=0),
 images text[] not null default '{}',
 active bool default true, featured bool default false, best bool default false, is_new bool default true,
 created_at timestamptz default now());

create table settings(id int primary key check(id=1), data jsonb not null);
insert into settings values(1,'{"inside":70,"outside":130,"hero_title":"Time, worn well","hero_sub":"Wristwatches delivered across Bangladesh"}');

create table orders(
 id uuid primary key default gen_random_uuid(), code text unique not null,
 name text, phone text, alt text, address text, district text, upazila text, notes text,
 pay text check(pay in('COD','bKash','Nagad')), trx text,
 items jsonb, subtotal int, delivery int, total int,
 status text not null default 'Pending' check(status in('Pending','Confirmed','Processing','Shipped','Delivered','Cancelled')),
 created_at timestamptz default now());

alter table admins enable row level security;
alter table products enable row level security;
alter table settings enable row level security;
alter table orders enable row level security;
create policy a on products for select using(active or is_admin());
create policy b on products for all using(is_admin()) with check(is_admin());
create policy c on settings for select using(true);
create policy d on settings for update using(is_admin()) with check(is_admin());
create policy e on orders for all using(is_admin()) with check(is_admin());

-- Customers order only through this function; prices come from the database.
create function place_order(o jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare i jsonb; p products; q int; list jsonb:='[]'; sub int:=0; fee int; r orders;
begin
 if coalesce(o->>'phone','') !~ '^(\+?88)?01[3-9][0-9]{8}$' then raise exception 'Invalid mobile number'; end if;
 if length(trim(coalesce(o->>'name','')))<2 or length(trim(coalesce(o->>'address','')))<8
   or coalesce(o->>'district','')='' or coalesce(o->>'upazila','')='' then raise exception 'Please complete name and address'; end if;
 if coalesce(jsonb_array_length(o->'items'),0) not between 1 and 20 then raise exception 'Cart is empty or too large'; end if;
 if (select count(distinct x->>'id')<>count(*) from jsonb_array_elements(o->'items') x) then raise exception 'Duplicate item'; end if;
 for i in select * from jsonb_array_elements(o->'items') loop
  q:=(i->>'qty')::int;
  select * into p from products where id=(i->>'id')::uuid and active for update;
  if p.id is null or q is null or q<1 or q>p.stock then raise exception 'Not enough stock: %',coalesce(p.name,'item'); end if;
  update products set stock=stock-q where id=p.id;
  list:=list||jsonb_build_object('id',p.id,'name',p.name,'price',p.price,'qty',q);
  sub:=sub+p.price*q;
 end loop;
 select (data->>(case when o->>'district'='Dhaka' then 'inside' else 'outside' end))::int into fee from settings;
 insert into orders(code,name,phone,alt,address,district,upazila,notes,pay,trx,items,subtotal,delivery,total)
 values('BDW-'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,10)),
  o->>'name',o->>'phone',o->>'alt',o->>'address',o->>'district',o->>'upazila',o->>'notes',o->>'pay',o->>'trx',
  list,sub,fee,sub+fee) returning * into r;
 return to_jsonb(r);
end$$;

create function track_order(c text, ph text) returns jsonb language sql security definer set search_path=public as
$$select jsonb_build_object('code',code,'status',status,'total',total,'items',items) from orders where code=upper(trim(c)) and phone=trim(ph)$$;

-- Cancelling returns stock; un-cancelling takes it again.
create function restock() returns trigger language plpgsql security definer set search_path=public as $$
begin
 if (old.status='Cancelled') <> (new.status='Cancelled') then
  update products p set stock=p.stock+(case when new.status='Cancelled' then 1 else -1 end)*(x->>'qty')::int
  from jsonb_array_elements(new.items) x where p.id=(x->>'id')::uuid;
 end if;
 return new;
end$$;
create trigger restock after update of status on orders for each row execute function restock();

insert into storage.buckets(id,name,public) values('images','images',true);
create policy img on storage.objects for all to authenticated
 using(bucket_id='images' and public.is_admin()) with check(bucket_id='images' and public.is_admin());
