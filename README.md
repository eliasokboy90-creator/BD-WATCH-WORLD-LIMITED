# BD Watch World Limited: setup

## 1. Database (supabase.com)
1. Create an account and a new project.
2. SQL Editor: run schema.sql, then run update-delivery.sql. (If schema.sql is already installed, run only update-delivery.sql.)
3. Authentication > Users > Add user (your email, a strong password, auto-confirm).
4. Copy that user's UID, then run: insert into admins values('PASTE-UID');
5. Authentication > Sign In / Providers: turn off "Allow new users to sign up".
6. Project Settings > API: copy the Project URL and anon public key into config.js.

## 2. Publish (vercel.com)
1. Create a GitHub account, a new repository, and upload these files.
2. In Vercel: Add New > Project > import the repository > Framework "Other" > Deploy.
No environment variables or build step are needed; settings are in config.js.

## 3. Your domain
Vercel project > Settings > Domains > add the domain, then enter the DNS records Vercel shows at your domain seller.

## 4. First use
Open your-site/#admin. In Settings add your logo, banner, phone, WhatsApp (8801XXXXXXXXX), delivery charges, bKash/Nagad instructions. Then add products.
Place one test order and check it in Orders before announcing the shop.
