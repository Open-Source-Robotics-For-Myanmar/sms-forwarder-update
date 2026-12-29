# SMS Forwarder (Android)

## တည်ဆောက်ခြင်း

၁။ လက်ရှိစက်တွင် ထည့်ပြီးသား Flutter၊ Android SDK နှင့် Android Studio JBR ကို အသုံးပြုပါ။ SDK download ကို build တွင် ပိတ်ထားသည်။ လိုအပ်သော SDK package မရှိပါက မိမိခွင့်ပြုချက်ဖြင့် Android Studio မှ ထည့်ပါ။

```bash
cd /home/mr_robot/Desktop/Git/sms_forwarder/mobile_app
export JAVA_HOME=/home/mr_robot/.android-studio/jbr
export ANDROID_HOME=/home/mr_robot/Android/Sdk
/home/mr_robot/.flutter/bin/flutter pub get
/home/mr_robot/.flutter/bin/flutter analyze
/home/mr_robot/.flutter/bin/flutter test
/home/mr_robot/.flutter/bin/flutter build apk --debug
```

၂။ APK သည် `build/app/outputs/flutter-apk/app-debug.apk` တွင် ရှိမည်။ ဖုန်းတွင် USB debugging ဖွင့်ပြီး ချိတ်ဆက်ထားလျှင် အောက်ပါအတိုင်း ထည့်သွင်းနိုင်သည်။

```bash
/home/mr_robot/Android/Sdk/platform-tools/adb devices
/home/mr_robot/Android/Sdk/platform-tools/adb install -r /home/mr_robot/Desktop/Git/sms_forwarder/mobile_app/build/app/outputs/flutter-apk/app-debug.apk
```

## Release APK တည်ဆောက်ခြင်း

Release APK ကို debug APK မှ ခွဲခြားပြီးရရှိနိုင်သည်။ Release build တွင် Flutter debug banner ပျောက်မည်၊ အပင်မခံသော debug signing မသုံးဘဲ private upload keystore ဖြင့် sign လုပ်မည်။

```bash
cd /home/phyo/Desktop/Git/sms_forwarder/mobile_app
flutter clean
flutter pub get
flutter analyze
flutter build apk --release
```

Release APK နေရာ:

```text
build/app/outputs/flutter-apk/app-release.apk
```

ဖုန်းထဲ ထည့်သွင်းရန်:

```bash
adb devices
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

Debug app နှင့် release app တို့သည် signing key မတူပါက Android တွင် တိုက်ရိုက် update မလုပ်နိုင်ပါ။ အောက်ပါနည်းဖြင့် debug app ကို ဖယ်ရှားပြီး release app ကို ပြန်ထည့်သွင်းနိုင်သည်။

```bash
adb uninstall com.example.sms_forwarder
adb install build/app/outputs/flutter-apk/app-release.apk
```

အဟောင်းကို uninstall လုပ်ပါက app-local data များ ပျောက်နိုင်သဖြင့် မလိုအပ်ပါက လိုအပ်သော backup ကို မပြုမီ စစ်ပါ။

Release build တွင် အောက်ပါတို့ ပြင်ဆင်ပြီးဖြစ်သည်။

- `android/app/build.gradle.kts` တွင် release signing config သတ်မှတ်ထားသည်။
- Release build တွင် minify နှင့် resource shrink ကို ဖွင့်ထားသည်။
- Main app၊ database error page နှင့် email composer တို့တွင် `debugShowCheckedModeBanner: false` ကို သတ်မှတ်ထားသဖြင့် release/debug အစမ်း run တွင်လည်း debug banner ပါအနီရောင်အလံ ကို မပြပေ။
- Signing information ကို `android/key.properties` တွင်၊ private keystore ကို `android/app/upload-keystore.jks` တွင် သိမ်းထားသည်။
- `flutter analyze` သည် အမှားမရှိကြောင်း စစ်ပြီးဖြစ်သည်။
- Release APK ကို အောင်မြင်စွာ build ထုတ်ပြီး APK signature ကို Android `apksigner` ဖြင့် စစ်ဆေးပြီးဖြစ်သည်။
- Connected Android device ထဲသို့ release APK ကို install ပြီး၊ app ကို launcher မှ စတင်ကြည့်နိုင်သော အခြေအနေ ရှိသည်။

Release signing information နှင့် private keystore/password များကို Git၊ README၊ screenshot သို့မဟုတ် chat တွင် မတင်ပါနှင့်။ Keystore/password ပျောက်ဆုံးလျှင် ထို signing key ဖြင့် update APK ထုတ်မရတော့နိုင်သည်။ Keystore နှင့် password ကို လုံခြုံစွာ backup လုပ်ထားပါ။

## အသုံးပြုခြင်း

၁။ SMS ပို့နိုင်သော SIM၊ လိုင်းနှင့် လက်ကျန်ငွေ ရှိရမည်။ Dual-SIM ဖြစ်ပါက confirmation dialog ရှိ **Send using** dropdown မှ SIM 1/SIM 2 သို့မဟုတ် default SMS SIM ကို ရွေးနိုင်သည်။ SIM မတွေ့လျှင် default ကိုသုံးမည်။

၂။ **Contacts** တွင် Name ထည့်ပါ။ ဖုန်းနံပါတ် မရှိလည်း သိမ်းနိုင်ပြီး Email၊ Phone Number 1/2၊ Joined Class 1/2/3၊ Joined Date၊ Country၊ Township တို့ကို လိုလျှင် ဖြည့်နိုင်သည်။ Joined Date ကို နှိပ်၍ ပြက္ခဒိန်မှ ရွေးပါ။ ရှိပြီးသား contact ၏ နံပါတ်သည် Phone Number 1 တွင် ဆက်ရှိမည်။ ဖုန်း၏ contacts များကို ဖတ်ယူခြင်း မရှိပါ။ **Templates** တွင် ခေါင်းစဉ်နှင့် SMS စာသား ဖန်တီးပါ။

၃။ **Send** တွင် template နှင့် လက်ခံသူများ ရွေးပြီး **Review and send** ကိုနှိပ်ပါ။ ကျောင်းသားတစ်ဦးစီ၏ ဖြည့်ထားသော နံပါတ်အားလုံးသို့ ပို့မည်။ စစ်ဆေးသည့်နေရာတွင် ပြထားသော နံပါတ်အတိအကျကိုသာ ပို့မည် (space နှင့် hyphen ဖယ်ထားသည်)။ ကျောင်းသားတစ်ဦး၏ နံပါတ်နှစ်ခု တူပါက တစ်ကြိမ်သာပို့ပြီး စစ်ဆေးသည့်နေရာတွင် ဖော်ပြမည်။ ကျောင်းသားမတူလျှင် နံပါတ်တူသော်လည်း တစ်ဦးစီအတွက် ပို့မည်။ စာသား၊ နံပါတ်နှင့် ကုန်ကျစရိတ် ဖြစ်နိုင်ခြေကို စစ်ပြီးမှ **Send now** ဖြင့် အတည်ပြုပါ။ ရလဒ်များကို နံပါတ်တစ်ခုစီအလိုက် ပြသည်။ ပထမဆုံးအကြိမ် Android ၏ SMS permission ကို ခွင့်ပြုရမည်။ ပိတ်ထားလျှင် Android App settings မှ ပြန်ဖွင့်ပါ။

**Students ကို operator အလိုက် ရွေးပို့ခြင်း**

1. **Send → Open Student List & Select** ကိုနှိပ်ပါ။
2. Class Type ကိုရွေးပါ။ မလိုပါက **All Class Types** ကိုရွေးနိုင်သည်။
3. **Mobile Operator** dropdown မှ **MPT**, **U9**, **ATOM**, **Mytel**, **Other** သို့မဟုတ် **All Operators** ကိုရွေးပါ။
4. ထို operator အပေါ်မူတည်ပြီး စစ်ထုတ်ထားသော student များကိုကြည့်ပါ။
5. အားလုံးပို့လိုပါက **Select all shown** ကိုနှိပ်ပါ။ ပို့မည့်နံပါတ်များကို confirmation dialog တွင် အတိအကျပြန်စစ်ပါ။

Operator ခွဲခြားခြင်းသည် Myanmar phone prefix ပေါ်မူတည်သည်။

- `092`, `093`, `094`, `095`, `098` ဖြင့် စသော နံပါတ်များကို **MPT** အဖြစ် ခွဲခြားသည်။
- `099` ဖြင့် စသော နံပါတ်များကို **U9** အဖြစ် ခွဲခြားသည်။
- `096` ဖြင့် စသော နံပါတ်များကို **Mytel** အဖြစ် ခွဲခြားသည်။
- `097` ဖြင့် စသော နံပါတ်များကို **ATOM** အဖြစ် ခွဲခြားသည်။
- +95၊ 0095 သို့မဟုတ် 95 နံပါတ် format ကို Myanmar local format `0XX...` သို့ ပြောင်းပြီး prefix ဖြင့် စစ်သည်။

**Other** တွင် `+` သို့မဟုတ် `00` ဖြင့် စသော နိုင်ငံခြားနံပါတ်များသာ ပါဝင်သည်။ Myanmar prefix မသိသော local နံပါတ်များကို **Other** ထဲ မထည့်ပါ။ Student တစ်ဦးကို operator အလိုက်ရွေးလျှင် ထို operator နှင့် ကိုက်ညီသော နံပါတ်ကိုသာ ပို့မည်။ Operator မှန်ကန်မှုကို လုံးဝအာမမခံနိုင်သဖြင့် မပို့မီ confirmation စာရင်းကို စစ်ရမည်။

၄။ Android ၏ sent callback သည် ပို့ခြင်းအခြေအနေသာ ဖြစ်ပြီး လက်ခံသူထံ ရောက်ရှိကြောင်း အာမခံချက် မဟုတ်ပါ။ Delivery callback မပါပါ။ အချိန်ကုန်ပြီး status unknown သို့မဟုတ် multipart အချို့ fail ဖြစ်လျှင် အချို့ ပို့ပြီးဖြစ်နိုင်သောကြောင့် ထပ်မပို့မီ စစ်ဆေးပါ။ App ပိတ်ခြင်း၊ process ရပ်ခြင်းတို့ကြောင့်လည်း ရလဒ် ပျောက်နိုင်သည်။ Unicode/ရှည်လျားသော စာသားကို Android က အပိုင်းခွဲ၍ ပို့ပြီး အပိုင်းအလိုက် ကုန်ကျနိုင်သည်။

၅။ **History** ကိုဖွင့်ပြီး ရှင်းလင်းချက်ကို ဖတ်ပါ။ **Allow SMS history** ကို ကိုယ်တိုင်နှိပ်မှ Android ၏ `READ_SMS` ခွင့်ပြုချက်ကို တောင်းမည်။ ခွင့်ပြုပါက ဖုန်း၏ SMS inbox နှင့် sent records ကို conversation အလိုက် ကြည့်နိုင်သည်။ ပြန်လည်စစ်ရန် refresh ခလုတ်ကို နှိပ်ပါ။ App သို့ ပြန်ဝင်သည့်အခါလည်း ပြန်ဖတ်သည်။ ငြင်းဆိုထားလျှင် Android App settings တွင် ခွင့်ပြုနိုင်သည်။ Default SMS app ကို ပြောင်းရန် မလိုပါ။

Conversation ကိုဖွင့်ပြီးမှတ်တမ်းတစ်ခုချင်း၏ delete icon ကိုနှိပ်ပါ။ **Delete** ကိုပြန်အတည်ပြုရမည်။ App မှတင်သွင်းပြီး သိမ်းထားသော sent log များကို app SQLite မှဖျက်မည်။ Android SMS provider ရှိ inbox/sent SMS များကို ဖျက်ရန် Android သည် app ကို SMS default app အဖြစ် သတ်မှတ်ထားခြင်း သို့မဟုတ် အခြားစနစ်ကန့်သတ်ချက်များရှိနိုင်သည်။ Non-default app အသုံးပြုသည့်အချိန်တွင် device SMS ကို ဖျက်မရနိုင်ပါ။

History တွင် conversation တစ်ခုကို ကြာကြာဖိ (long press) လျှင် ၎င်း conversation ထဲရှိ message အားလုံးကို ရွေးနိုင်သည်။ Conversation အတွင်းမှ message ကို ဖိလျှင် ရွေး/ရွေးမှုပြန်လည်ဖယ်ရှားနိုင်သည်။ **Select all** checkbox ကို နှိပ်၍ ပြသထားသော SMS entries အားလုံးကို ရွေးနိုင်သည်။ မဖျက်လိုသော message များကို ရွေးထားမှုမှ ပြန်ဖယ်နိုင်သည်။ ရွေးထားပြီးနောက် delete icon ကိုနှိပ်၍ အတည်ပြုပြီးမှ ရွေးထားသော entries အားလုံးကို ဖျက်နိုင်သည်။ **X** ကိုနှိပ်၍ ရွေးမှုအားလုံးကို ပယ်ဖျက်နိုင်သည်။

## Workbook ကို import ပြုလုပ်ခြင်း

၁။ အောက်ပါ local file သည် ကိုယ်ရေးအချက်အလက်ပါသော import artifact ဖြစ်ပြီး permission 600 ဖြင့် သိမ်းထားသည်။ Source spreadsheet ကို APK ထဲ မထည့်ပါ။ ဤဖိုင်ကို လိုအပ်ချိန်မှသာ ဖုန်းသို့ ကူးပါ။

```bash
/home/mr_robot/Android/Sdk/platform-tools/adb devices -l
/home/mr_robot/Android/Sdk/platform-tools/adb push /home/mr_robot/.local/share/sms_forwarder/rom-students-import-private.json /sdcard/Download/rom-students-import-private.json
```

၂။ ဖုန်းပေါ်တွင် **Contacts → Import JSON** နှိပ်ပြီး Downloads မှ `rom-students-import-private.json` ရွေးပါ။ ပြထားသည့် row အရေအတွက်ကို စစ်ပြီး **Import** ကို ကိုယ်တိုင် အတည်ပြုပါ။ ရှိပြီးသား contacts/templates ကို မဖျက်၊ မထပ်ရေးပါ။ တူညီသော source ကို ထပ်ရွေးလျှင် ယခင် row များကို ထပ်မထည့်ပါ။ ဖုန်း Downloads ထဲရှိ မူရင်း JSON သည် အခြား app/user များ မြင်နိုင်သောကြောင့် import ပြီးသည်နှင့် ဖုန်း၏ Files app မှ ကိုယ်တိုင် ဖျက်ပါ။

၃။ Source column S သည် phone 2 မဟုတ်ဘဲ operator label ဖြစ်သည်။ `Foreign` label သည် နိုင်ငံ သက်သေ မဟုတ်ပါ။ Country မသိလျှင် Unknown ဖြစ်နေမည်။ Source phone အားလုံးကို unconfirmed အဖြစ်သာ သိမ်းသည်။ Contact ကို Edit ဖွင့်၍ raw source phone ကို ကြည့်ပြီး သီးခြားအတည်ပြုပြီးမှ Phone Number 1/2 တွင် ကိုယ်တိုင် ဖြည့်ပါ။ Numeric cell များ၏ မူလ leading zero ကို ပြန်မသိနိုင်ပါ; မခန့်မှန်းပါနှင့်။

၄။ **Contacts** နှင့် **Send → Filter recipients** တွင် joined class, country, phone type, source operator ဖြင့် filter လုပ်နိုင်သည်။ Filter ပြောင်းသော်လည်း ယခင်ရွေးထားသော contact များ ရွေးထားဆဲဖြစ်သည်။ Send မလုပ်မီ confirmation တွင် စာရင်းကို စစ်ပါ။

## Source phone နံပါတ်များကို Phone 1 သို့ ဖြည့်ခြင်း

၁။ **Contacts** screen အောက်ပိုင်းရှိ **Use source phones for empty Phone 1** ကိုနှိပ်ပါ။
၂။ Popup တွင် ပြထားသော သဘောတူချက်ကိုစစ်ပြီး **Update Phone 1** ကိုနှိပ်ပါ။
၃။ Source phone ရှိသော်လည်း Phone 1 လွတ်နေသော student များကိုသာ valid phone အဖြစ်ဖြည့်သည်။
၄။ Phone 1 တွင် ရှိပြီးသား နံပါတ်ကို မအစားထိုးပါ။ Invalid/format မပြည့်မီသော source phone ကိုလည်း မထည့်ပါ။
၅။ Myanmar နံပါတ်များကို SMS ပို့နိုင်သောပုံစံသို့ normalize လုပ်သည်။ ဥပမာ `9784037669` သည် `09784037669` ဖြစ်လာပြီး `959793055106` သည် `+959793055106` ဖြစ်လာနိုင်သည်။ Myanmar မဟုတ်သော နံပါတ် format မျိုးနှင့် မူရင်းနံပါတ်ကို confirmation တွင် စမ်းသပ်စစ်ဆေးရမည်။

## SMTP email

App တွင် Gmail နှင့် အခြား SMTP server ကို အသုံးပြုနိုင်သည်။ Password ကို device secure storage တွင်သာ သိမ်းသည်။ 465 သည် TLS; 587/2525 သည် STARTTLS ဖြစ်ပြီး invalid certificate နှင့် unencrypted fallback ကို လက်မခံပါ။ Credentials ကို README၊ source၊ chat သို့မဟုတ် screenshot ထဲ မထည့်ပါနှင့်။

### Gmail settings ရယူခြင်း

၁။ Google Account သို့ ဝင်ပါ။

- Browser တွင် https://myaccount.google.com/ ကိုဖွင့်ပါ။
- Gmail အကောင့်ကို ပို့မည့်ပုံစံအဖြစ် ရွေးပါ။ ဥပမာ `smsforwarderexample@gmail.com` ဖြစ်နိုင်သည်။
- Gmail account password ဖြင့် sign in ပါ။

၂။ 2-Step Verification ကို ဖွင့်ပါ။

- [Google Account Security](https://myaccount.google.com/security) ကိုဖွင့်ပါ။
- **Security** ကိုနှိပ်ပါ။
- **How you sign in to Google** အောက်ရှိ **2-Step Verification** ကိုနှိပ်ပါ။
- ဖွင့်ရန်အတွက် Gmail password ထည့်ပါ။
- ဖုန်း message၊ Google prompt၊ authenticator app သို့မဟုတ် အသုံးပြုရန်အဆင်ပြေသော နည်းလမ်းကို ရွေးပါ။
- ပြီးဆုံးပါက **2-Step Verification** အောက်တွင် `On` ဟုပေါ်ရမည်။

၃။ Gmail App Password တစ်ခု ဖန်တီးပါ။

- [Google Account App passwords](https://myaccount.google.com/apppasswords) ကို browser တွင်ဖွင့်ပါ။
- 2-Step Verification မရှိပါက အရင် အထက်ကအဆင့်ဖြင့် `On` လုပ်ပါ။
- App password စာမျက်နှာတွင် စာရင်းမပါလျှင်၊ https://myaccount.google.com/security ကိုဖွင့်ပြီး **2-Step Verification → App passwords** ကိုရှာပါ။
- **App name** နေရာတွင် ဥပမာ `SMS Forwarder` ဟုရိုက်ပါ။
- **Create** ကိုနှိပ်ပါ။
- Google က 16-character password ပေးပါမည်။ ဥပမာ `abcd efgh ijkl mnop`၊ သို့မဟုတ် `abcdefghijklmnop`။
- ဤ password ကိုသာ App settings တွင်သုံးပါ။ Gmail account password ကို SMTP password အဖြစ် မထည့်ပါနှင့်။
- Google မရရှိထားသေးသော App password ကို README မှာ တကယ်နဲ့မတူ စမ်းသပ်ပုံဥပမာအဖြစ်သာ ထည့်ပါ။

Google Workspace/Gmail for work အကောင့်ဖြစ်ပါက App passwords menu မပေါ်နိုင်ပါ။ ၎င်းဖြစ်လျှင် Workspace admin ကို 2-Step Verification အောက်ရှိ App passwords ကိုခွင့်ပြုရန် တောင်းပါ။

### App ထဲတွင် Gmail Configure လုပ်ခြင်း

၁။ App ကိုဖွင့်ပြီး **Send** သို့သွားပါ။
၂။ **SMTP settings** ကိုနှိပ်ပါ။
၃။ Provider dropdown တွင် **Gmail** ကိုရွေးပါ။
၄။ Hostname အနေဖြင့် app က `smtp.gmail.com` ကိုအလိုအလျောက် ထည့်ပေးသည်။
၅။ **Sender email** နေရာတွင် Gmail address ကိုဖြည့်ပါ။

```text
smsforwarderexample@gmail.com
```

၆။ **Password** နေရာတွင် Gmail account password မထည့်ဘဲ Google မှရလာသော 16-character App Password ကိုဖြည့်ပါ။

```text
abcdefghijklmnop
```

Google ပြသသော password တွင် ကြားနေရာရှိပါက ကြားနေရာကို ဖယ်ပြီးလည်းရပါသည်။

၇။ **587 — STARTTLS** ကိုရွေးပါ။ TLS ကို 465 ဖြင့်လည်းရွေးနိုင်သော်လည်း Gmail ပုံမှန်အတွက် 587 ကိုအကြံပြုသည်။

```text
SMTP hostname: smtp.gmail.com
Sender email: smsforwarderexample@gmail.com
Port: 587
Security: STARTTLS
Password: Gmail 16-character App Password
```

၈။ **Save SMTP settings** ကိုနှိပ်ပါ။ `Saved securely on this device.` ဟုပေါ်ပါက သိမ်းပြီးဖြစ်သည်။

Password မပြောင်းလိုပါက နောက်တစ်ကြိမ် settings ဖွင့်သည့်အခါ **Password** လိုင်းကို ဗလာထားပြီး save လို့ရသည်။ Password အသစ်ထည့်လိုပါက ထည့်ထားသော password ကို replace လုပ်ပါ။

Gmail App Password ကို revoke လုပ်လိုပါက Google Account App passwords စာမျက်နှာသို့ဝင်ပြီး app name ဖြင့်ဖျက်ပါ။

### အခြား SMTP server Configure လုပ်ခြင်း

၁။ **SMTP settings** ကိုဖွင့်ပါ။
၂။ Provider dropdown မှ **Other SMTP server** ကိုရွေးပါ။
၃။ Provider panel/mailbox panel မှာဖော်ပြထားသော SMTP hostname ကိုထည့်ပါ။
၄။ Full sender email address၊ mailbox password သို့မဟုတ် provider token/password ကိုဖြည့်ပါ။
၅။ Provider မှညွှန်ကြားသော port ကိုရွေးပါ။ 465 သည် TLS; 587/2525 သည် STARTTLS ဖြစ်သည်။
၆။ **Save SMTP settings** ကိုနှိပ်ပါ။

ဥပမာ MXroute mailbox အတွက် provider သတ်မှတ် hostname၊ full mailbox email နှင့် mailbox password/token ကိုသာ သုံးပါ။ MXroute hostname ကို Gmail username/password နဲ့ မရောနှောပါနှင့်။

### Email ပို့ခြင်း

၁။ **Send** တွင် email လိပ်စာဖြည့်ထားသော recipients များကိုရွေးပါ။
၂။ **Compose email to selected** ကိုနှိပ်ပါ။
၃။ ဖုန်းနံပါတ်မရှိသော်လည်း valid email ရှိသော contact ကိုလည်း ရွေးနိုင်သည်။
၄။ Template ကိုဖွင့်သည့်အခါ template name သည် Subject အဖြစ်၊ template value သည် Message အဖြစ် အလိုအလျောက်ဖြည့်နိုင်သည်။ ထို့နောက် ကိုယ်တိုင် ပြင်နိုင်သည်။
၅။ **Review email** ဖြင့် recipients၊ Subject နှင့် Message ကိုကြိုစစ်ပါ။
၆။ **Send emails** ကိုနှိပ်ပြီးမှန်ကန်မှ confirmation dialog တွင် အတည်ပြုပါ။
၇။ တစ်ဦးချင်းအတွက် သီးခြား SMTP message ပို့သည်။ Recipient အလိုက် SMTP accepted/failed အခြေအနေကို local History တွင်မှတ်သည်။ SMTP accepted ချိန်သည် လက်ခံသူ mailbox ကို delivery ရောက်ကြောင်း အာမမခံပါ။

Gmail သည် provider-specific sending limit/spam policy များရှိသည်။ App အတွင်း local limit များသည် လက်တစ်လက်စာအတွက်သာဖြစ်ပြီး Gmail ၏ server limit၊ Workspace policy သို့မဟုတ် MXroute limit ကို အစားထိုးမပြုနိုင်ပါ။ Provider ၏ တရားဝင် limit ကို ကိုယ်တိုင်စစ်ပြီး ပို့ပါ။

## ကိုယ်ရေးအချက်အလက်နှင့် ကန့်သတ်ချက်

- Contact နှင့် template များကို ဖုန်းအတွင်း SQLite တွင် သိမ်းသည်။ Firebase မသုံးပါ။ Email ပို့သောအခါ စာနှင့် လက်ခံသူလိပ်စာကို သတ်မှတ်ထားသော SMTP server သို့ ပို့သည်။ App ဖျက်လျှင် local ဒေတာလည်း ပျက်သွားမည်။
- History သည် Android SMS provider မှ inbox/sent SMS ကို ဖတ်သည်။ App သတ်မှတ်ထားသော sent log ကို app SQLite မှ ဖျက်နိုင်သည်။ Android SMS provider မှ SMS ကို ဖျက်နိုင်မရနိုင်မှုသည် Android ၏ default SMS app အခွင့်အာဏာများနှင့် စနစ်ကန့်သတ်ချက်များအပေါ် မူတည်သည်။ App သည် SMS များကို app ၏ SQLite ထဲ ကူးသိမ်းခြင်း၊ ကွန်ရက်သို့ လွှဲပို့ခြင်း၊ သို့မဟုတ် ဖုန်း contacts များကို ဖတ်ခြင်း မလုပ်ပါ။ ခွင့်ပြုချက်ကို Android settings မှ ပြန်ရုပ်သိမ်းနိုင်သည်။
- History တွင် provider ၌ ရှိသည့် inbox/sent SMS သာ ပါသည်။ MMS၊ RCS၊ private messaging app များနှင့် provider တွင် မသိမ်းခဲ့သည့် SMS များ မပါနိုင်ပါ။ Conversation များကို provider ၏ thread ID ဖြင့် အုပ်စုဖွဲ့သည်။ https://developer.android.com/reference/android/provider/Telephony.Sms
- Android cloud auto backup ကို `allowBackup=false` ဖြင့် ပိတ်ထားသည်။ သို့သော် Android ဗားရှင်းနှင့် ထုတ်လုပ်သူအလိုက် device-to-device transfer တွင် ဤ setting ကို မလိုက်နာနိုင်သဖြင့် လျှို့ဝှက်ဒေတာအတွက် သတိထားပါ။
- Google Play တွင် `READ_SMS` နှင့် `SEND_SMS` အသုံးပြုခွင့်ကို ကန့်သတ်ထားသည်။ Default SMS app မဟုတ်သော ဤ app သည် Play Store ထုတ်ဝေရန် အရည်အချင်းမပြည့်မီနိုင်ပါ။ သတ်မှတ်ချက်နှင့် ခြွင်းချက်များကို သီးခြားစစ်ဆေးပါ: https://support.google.com/googleplay/android-developer/answer/10208820
- Debug APK သည် release signing မဟုတ်ပါ။ ဖုန်း/SIM ပေါ် တကယ့် SMS ပို့ခြင်းနှင့် လက်ခံခြင်းကို သီးခြားစမ်းသပ်ရန် လိုအပ်သည်။
