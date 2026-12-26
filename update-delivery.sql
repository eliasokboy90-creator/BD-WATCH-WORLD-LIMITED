-- Run once in the Supabase SQL Editor, after schema.sql.
alter table orders add column if not exists location text check(location in('inside','outside'));
update settings set data=data||'{"inside":60,"outside":120}';

create or replace function place_order(o jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare i jsonb; p products; q int; list jsonb:='[]'; sub int:=0; fee int; r orders; w text:=o->>'location';
begin
 if coalesce(o->>'phone','') !~ '^(\+?88)?01[3-9][0-9]{8}$' then raise exception 'Invalid mobile number'; end if;
 if length(trim(coalesce(o->>'name','')))<2 or length(trim(coalesce(o->>'address','')))<8
   or coalesce(o->>'district','')='' or coalesce(o->>'upazila','')='' then raise exception 'Please complete name and address'; end if;
 if w is null or w not in('inside','outside') then raise exception 'Select a delivery location'; end if;
 if w='inside' and o->>'district'<>'Dhaka' then raise exception 'Inside Dhaka applies only to Dhaka district'; end if;
 select (data->>w)::int into fee from settings where id=1;
 if fee is null or fee<0 then raise exception 'Delivery charge is not set'; end if;
 if (o->>'fee')::int is distinct from fee then raise exception 'Delivery charge has changed. Please check the new total and order again.'; end if;
 if coalesce(jsonb_array_length(o->'items'),0) not between 1 and 20 then raise exception 'Cart is empty or too large'; end if;
 if (select count(distinct x->>'id')<>count(*) from jsonb_array_elements(o->'items') x) then raise exception 'Duplicate item'; end if;
 for i in select * from jsonb_array_elements(o->'items') loop
  q:=(i->>'qty')::int;
  select * into p from products where id=(i->>'id')::uuid and active for update;
  if p.id is null or q is null or q<1 or q>p.stock then raise exception 'Not enough stock: %',coalesce(p.name,'item'); end if;
  update products set stock=stock-q where id=p.id;
  list:=list||jsonb_build_object('id',p.id,'name',p.name,'price',p.price,'original',p.original_price,'qty',q);
  sub:=sub+p.price*q;
 end loop;
 insert into orders(code,name,phone,alt,address,district,upazila,notes,pay,trx,location,items,subtotal,delivery,total)
 values('BDW-'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,10)),
  o->>'name',o->>'phone',o->>'alt',o->>'address',o->>'district',o->>'upazila',o->>'notes',o->>'pay',o->>'trx',
  w,list,sub,fee,sub+fee) returning * into r;
 return to_jsonb(r);
end$$;
