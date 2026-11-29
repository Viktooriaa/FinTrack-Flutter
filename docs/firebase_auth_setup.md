# Підключення Firebase Authentication

FinTrack надсилає листи підтвердження через Firebase Authentication. Конфігурація для Android генерується FlutterFire CLI в `lib/firebase_options.dart`.

## Налаштування Firebase

1. Створіть проєкт у [Firebase Console](https://console.firebase.google.com/).
2. Увійдіть у Firebase CLI (`firebase login`) та активуйте FlutterFire CLI:

```powershell
dart pub global activate flutterfire_cli
```

3. У корені Flutter-проєкту виконайте конфігурацію для потрібних платформ:

```powershell
dart pub global run flutterfire_cli:flutterfire configure --project=ВАШ_PROJECT_ID
```

4. У Firebase Console відкрийте **Authentication → Sign-in method** і ввімкніть **Email/Password**.
5. Оновіть залежності та перезапустіть застосунок:

```powershell
flutter pub get
```

Не потрібно передавати API key через `--dart-define`: застосунок використовує `firebase_options.dart`, створений FlutterFire CLI.

Після натискання «Зареєструватися» Firebase створить обліковий запис і надішле лист із посиланням. Після переходу за ним користувач повертається в застосунок і натискає «Я підтвердив email». Непідтверджений користувач не переходить на головний екран.

Підтвердження email засвідчує доступ до поштової скриньки, а не перевіряє паспорт чи інший державний документ.

## Вхід за номером телефону

Екран входу за телефоном надсилає SMS-код через Firebase Authentication. Перший успішний вхід за номером автоматично створює Firebase-акаунт; профіль і дані застосунку прив'язуються до його UID.

1. У Firebase Console відкрий **Authentication → Sign-in method** і ввімкни **Phone**.
2. Відкрий **Project settings → Your apps → Android app** і додай SHA-1 та SHA-256 від debug-підпису. Переглянути їх можна так:

```powershell
cd android
.\gradlew.bat signingReport
cd ..
```

3. Під час розробки можна додати тестові номери й коди в **Authentication → Settings → Phone numbers for testing**, щоб не витрачати SMS-квоту.
4. Переконайся, що `firebase_auth` установлено, потім виконай `flutter pub get` і повністю перезапусти застосунок.

Firebase вимагає номер у міжнародному форматі E.164, наприклад `+380...`. Доставка SMS залежить від країни, мережі та лімітів проєкту. На Android Firebase може автоматично прочитати SMS-код; на iOS потрібне коректне налаштування APNs/FCM згідно з [інструкцією Firebase для phone auth](https://firebase.google.com/docs/auth/flutter/phone-auth).

## Google-вхід

Кнопка «Продовжити з Google» використовує Google Sign-In для отримання Google ID token, а Firebase Authentication — для створення або входу в акаунт.

1. У Firebase Console відкрийте **Authentication → Sign-in method** і ввімкніть **Google**.
2. Переконайтеся, що застосунки додані у **Project settings → Your apps**:
   - Android package name: `com.example.fintrack`.
   - iOS bundle ID: `com.example.fintrack`.
3. Для Android додайте debug SHA-1 у налаштування Android-застосунку Firebase. Його можна подивитися командою:

```powershell
cd android
.\gradlew.bat signingReport
cd ..
```

4. Скопіюйте **Web OAuth client ID** у `GOOGLE_SERVER_CLIENT_ID`. Для iOS також скопіюйте **iOS OAuth client ID** у `GOOGLE_IOS_CLIENT_ID`.
5. Запустіть Android із Web OAuth client ID:

```powershell
flutter run `
  --dart-define="GOOGLE_SERVER_CLIENT_ID=ВАШ_WEB_OAUTH_CLIENT_ID"
```

Для iOS додайте ще:

```powershell
--dart-define="GOOGLE_IOS_CLIENT_ID=ВАШ_IOS_OAUTH_CLIENT_ID"
```

На iOS також додайте reversed client ID з `GoogleService-Info.plist` як URL scheme у `ios/Runner/Info.plist` під `CFBundleURLTypes`, як описано в [офіційних кроках Google Sign-In для iOS](https://pub.dev/packages/google_sign_in_ios).

Під час розробки OAuth consent screen має дозволяти твій Google акаунт у списку **Test users**. Для релізу потрібно завершити налаштування OAuth consent screen і додати SHA-1 сертифіката релізного підпису.

## Apple-вхід

Кнопка Apple використовує системний Sign in with Apple на iOS та веб-потік на Android, а отриманий ID token перевіряє Firebase Authentication. Запит захищений nonce; пароль Apple застосунок не отримує.

### Спільне налаштування

Для Apple Sign In потрібне активне членство в Apple Developer Program.

1. На [Apple Developer](https://developer.apple.com/account/resources/identifiers/list) увімкни **Sign in with Apple** для App ID `com.example.fintrack`.
2. У Firebase Console відкрий **Authentication → Sign-in method**, увімкни **Apple** і налаштуй Apple Service ID, Team ID, Key ID та приватний ключ Apple.
3. Переконайся, що FlutterFire конфігурацію згенеровано для поточної платформи. API key береться з `firebase_options.dart`.

### iOS

У Xcode відкрий `ios/Runner.xcworkspace`, вибери **Runner → Signing & Capabilities** і додай capability **Sign In with Apple** для App ID `com.example.fintrack`. У проєкті вже створено entitlement для цієї capability. Для фізичного пристрою потрібен коректний Apple team та provisioning profile.

### Android

Apple не має нативного Android-вікна входу: потрібні Apple Service ID і публічний HTTPS callback-сервер, який приймає Apple's `form_post` callback та повертає відповідь застосунку через `signinwithapple://callback`. Plugin docs містять вимоги до callback: [sign_in_with_apple — Android setup](https://pub.dev/packages/sign_in_with_apple#android). Сам URL callback має бути доданий у Return URLs Apple Service ID. Не вставляй приватний ключ Apple у Flutter-застосунок.

Після розгортання та налаштування callback запусти Android так:

```powershell
flutter run `
  --dart-define="APPLE_SERVICE_ID=ВАШ_APPLE_SERVICE_ID" `
  --dart-define="APPLE_REDIRECT_URI=https://ВАШ-ДОМЕН/callbacks/sign_in_with_apple"
```

`APPLE_REDIRECT_URI` має точно збігатися з Return URL у Apple Developer. У Firebase Authentication також має бути ввімкнений провайдер Apple. Android callback activity і перевірка `state` уже додані в застосунок; сам HTTPS endpoint треба розгорнути окремо.
