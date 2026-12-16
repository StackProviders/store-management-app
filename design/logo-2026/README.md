# My Store লোগো (২০২৬)

দুটো দোকানের দরজা মিলে একটা "m": ছোট দোকান, বড় দোকান, আর মাঝখানে সোনালি লেনদেন।
পুরো শিট: `brand-sheet.png` (একই জিনিস ব্রাউজারে: `brand-sheet.html`)।

| ফোল্ডার | কী আছে |
|---|---|
| `svg/` | আসল ভেক্টর ফাইল, যত বড়ই করা হোক ফাটে না। প্রেস, সাইনবোর্ড, ডিজাইনারকে এগুলোই দেবেন |
| `png/` | স্বচ্ছ পটভূমির ছবি: Facebook, WhatsApp, Word |
| `source/` | লোগোর জ্যামিতি আর সব ফাইল বানানোর স্ক্রিপ্ট |

**ফাইলের নাম:** `colour` = হালকা পটভূমি, `on-dark` = গাঢ় পটভূমি, `mono-dark` / `mono-white` = এক রঙের ছাপা।

**রঙ:** গাঢ় সবুজ `#053B2D` · সবুজ `#059669` · মিন্ট `#34D399` · সোনালি `#FFB627` · সাদা `#FFFFFF`

**ফন্ট:** Plus Jakarta Sans ExtraBold আর Noto Sans Bengali Bold (দুটোই OFL লাইসেন্স)। লোগোর লেখা আউটলাইন করা, ফন্ট ইনস্টল লাগে না।

অ্যাপের আইকন (Android, iOS, ওয়েব, Windows) আর Play Store-এর ছবি (`assets/branding/app_icon_512.png`) অ্যাপের ভেতরেই আছে, `python tool/make_icons.py .` দিয়ে তৈরি।

আবার বানাতে: `node source/build.js <sharp-এর পাথ>`, তারপর `node source/sheet.js brand-sheet.html`।
