# مصروفي (iOS)

تطبيق آيفون يحسب لك كم باقي من راتبك لين الراتب الجاي، وكم تقدر تصرف كل يوم.
يسجّل الصرف من رسائل البنك عن طريق الاختصارات، بدون ربط بنكي، وبياناتك تبقى في جوالك.

- SwiftUI و WidgetKit و App Intents (iOS 26 وفوق، مبني على iOS 27 SDK).
- قارئ رسائل البنك نفس `parser.js` حق [نسخة الويب](https://github.com/abdulaziz07070787-cloud/masroofi)، ويشتغل داخل JavaScriptCore.
- المشروع يتولّد بـ [XcodeGen](https://github.com/yonaskolb/XcodeGen) من `project.yml`، والبناء والاختبار والصور على GitHub Actions.
