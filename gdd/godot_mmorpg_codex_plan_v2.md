# خطة العمل الموسّعة: تحويل لعبة MMORPG (Solo-First) إلى Godot 4 — مُعدّة لنموذج Codex

> **الهدف:** بناء خطة تقنية شاملة وقابلة للتنفيذ لتحويل مشروع اللعبة إلى محرك **Godot 4.x** بأسلوب **Vibe Coding**، تدمج بين **عالم مفتوح بنظام المناطق والخرائط (مستوحى من Albion Online وSkyrim)**، **عناصر التطور الفردي (Solo Leveling)**، **توافق كامل مع الأصول المنجزة مسبقًا بالذكاء الاصطناعي (AI Sprite Sheets & Props)**، **ضوابط جودة التظليل (Shader Quality Controls)**، و**أتمتة فحص الجودة (Automated Asset QA)**، مع **معمارية Solo-First جاهزة للتوسع إلى Multiplayer لاحقًا**.

---

## 1. الرؤية المعمارية والقيود (Vision, Context & Constraints)

- **المحرك المستهدف:** Godot 4.x (GDScript، نظام Nodes/Scenes، دعم `@tool` و`@export` للتحكم المرئي الكامل من Inspector).
- **أسلوب التطوير:** Vibe Coding — سكربتات نظيفة وموثّقة بتعليقات واضحة، مع أداة محرر مرئية داخلية (**Engine Builder Lite**) لتقليل البرمجة اليدوية.
- **نموذج الإطلاق:** **Solo-First MMORPG** — إطلاق أولي فردي متكامل ومستقر، مع فصل منطق اللعب عن الشبكة (**Multiplayer-Ready Architecture**) لتسهيل تفعيل خادم موثوق (Authoritative Server) وتعدد اللاعبين مستقبلًا دون إعادة كتابة الأنظمة.
- **الأسلوب البصري:** عالم **3D / 2.5D Isometric** (أو منظور مائل قابل للتبديل) يعتمد على `Sprite3D` / `AnimatedSprite3D` بوضع `Billboard` للشخصيات والوحوش والعناصر البيئية، فوق تضاريس ثلاثية الأبعاد (Terrain / Grid Tiles).
- **مصدر الأصول (Assets):** أوراق **Sprite Sheets** وأصول بيئية مُولّدة مسبقًا بالذكاء الاصطناعي (AI-generated Assets).

---

## 2. هيكل المشروع الموسّع (Expanded Folder Structure)

```text
res://
├── assets/
│   ├── ai_spritesheets/          # الأصول الخام المنجزة مسبقًا بالذكاء الاصطناعي
│   │   ├── characters/
│   │   ├── monsters/
│   │   ├── npcs/
│   │   └── props/
│   ├── environment/              # خامات التضاريس، الأشجار، الصخور، المباني، البوابات (Gates)
│   ├── shaders/                  # ملفات التظليل المخصصة (.gdshader)
│   │   ├── sprite_lit_25d.gdshader
│   │   ├── outline_highlight.gdshader
│   │   └── water_fog_env.gdshader
│   └── metadata/                 # ملفات JSON / .tres لتعريفات الأبعاد والحركات والكيانات
├── data/
│   ├── zones/                    # بيانات مناطق العالم المفتوح (Zone Definitions .tres)
│   ├── items/                    # تعريفات الأسلحة، الدروع، والموارد
│   ├── skills/                   # تعريفات المهارات والقدرات
│   └── quests/                   # تعريفات المهام والأبراج المحصنة (Dungeons / Gates)
├── scripts/
│   ├── core/
│   │   ├── game_state.gd         # إدارة حالة اللعبة (Solo-First)
│   │   ├── save_manager.gd       # حفظ وتحميل التقدم محليًا (JSON/Resource)
│   │   └── net_abstraction.gd    # طبقة تجريدية جاهزة لـ Multiplayer / RPC مستقبلًا
│   ├── world/
│   │   ├── zone_manager.gd       # تحميل وتفريغ المناطق ديناميكيًا (Zone Streaming)
│   │   └── minimap_controller.gd # تحكم الخريطة المصغرة وخريطة العالم
│   ├── entities/
│   │   ├── base_entity.gd        # الفئة الأساسية (لاعب / وحش / NPC / مورد)
│   │   ├── player_controller.gd  # حركة، استهداف، استخدام مهارات، جمع موارد
│   │   ├── monster_ai.gd         # سلوكيات قابلة للتخصيص (ثابت، دورية، مطاردة، زعيم)
│   │   └── stats_component.gd    # مكون الإحصائيات (HP, MP, ATK, DEF, SPD, XP)
│   ├── solo_leveling/
│   │   ├── progression_system.gd # نظام المستويات، نقاط الإحصائيات، والترقية
│   │   ├── gate_dungeon_mgr.gd   # إدارة البوابات والأبراج المحصنة (Gates / Dungeons)
│   │   └── shadow_summon_mgr.gd  # نظام استدعاء الظلال/المرافقين (اختياري/قابل للتفعيل)
│   ├── tools/
│   │   ├── sprite_slicer.gd      # أداة @tool لتقطيع AI Sprite Sheets تلقائيًا
│   │   ├── asset_qa_checker.gd   # أداة أتمتة فحص جودة الأصول (Asset QA)
│   │   └── shader_quality_mgr.gd # أداة التحكم بمستويات جودة الشيدرات والإضاءة
│   └── editor/
│       └── world_builder_lite.gd # أداة سحب وإفلات ووضع الكيانات والعناصر على الشبكة
├── scenes/
│   ├── entities/
│   ├── zones/                    # مشاهد مناطق العالم المفتوح (مدينة، غابة، سهول، كهف)
│   ├── ui/                       # واجهات HUD، الخريطة، نافذة الحالة (Status Window)
│   └── main.tscn
└── project.godot
```

---

## 3. متطلبات لعبة MMORPG (العالم المفتوح والخريطة — بأسلوب Albion & Skyrim)

### أ. نظام المناطق المتدفقة (Zone-Based Open World)
1. تقسيم العالم إلى **مناطق (Zones)** مترابطة مثل Albion Online (مدن آمنة، سهول موارد، غابات، مناطق وحوش متوسطة وعالية الخطورة).
2. استخدام **`zone_manager.gd`** لتحميل المناطق المجاورة وتفريغ البعيدة بسلاسة (Async / Threaded Loading).
3. دعم **نقاط الانتقال (Portals / Zone Borders)** و**الأبراج المحصنة (Instances / Gates)** المستقلة.

### ب. الخريطة المصغرة وخريطة العالم (Minimap & World Map)
1. خريطة مصغرة تعرض موقع اللاعب، الوحوش القريبة، نقاط الموارد، والمدن.
2. خريطة عالم كاملة مع **ضباب الاستكشاف (Fog of War)** يُكشف تدريجيًا بأسلوب Skyrim عند زيارة المناطق الجديدة.
3. دعم العلامات (Waypoints / Quest Markers / Fast Travel Points).

### ج. الاستعداد للمولتي بلاير (Solo-First, Multiplayer-Ready)
1. عزل الأوامر (Move, Attack, Loot, UseSkill) عبر طبقة **`net_abstraction.gd`** بحيث تعمل محليًا في طور Solo اليوم، ويمكن ربطها لاحقًا بـ **Godot MultiplayerSpawner / MultiplayerSynchronizer / RPC** دون تعديل واجهات اللاعب أو الوحوش.
2. استخدام معرفات ثابتة (`entity_id`, `item_id`, `zone_id`) لكل كيان ومورد.

---

## 4. عناصر Solo Leveling (التطور والأنظمة القتالية)

1. **نافذة الحالة (Status Window):** عرض المستوى (Level)، الخبرة (XP)، نقاط الإحصائيات القابلة للتوزيع (STR, AGI, VIT, INT, PER)، واللقب (Title).
2. **المهام اليومية والعادية (Daily & World Quests):** مهام قتال وجمع واستكشاف تمنح مكافآت وXP.
3. **البوابات والأبراج المحصنة (Gates & Dungeons):** بوابات عشوائية أو ثابتة بمستويات خطورة (E, D, C, B, A, S)، تحتوي على موجات وحوش وزعيم (Boss) وغنائم نادرة.
4. **نظام المهارات والظلال (Skills & Optional Summons):** مهارات فعالة وكامنة تُدار عبر `Resource (.tres)`، مع إمكانية إضافة نظام مرافقين/ظلال في مرحلة لاحقة دون كسر التوازن.
5. **الموارد والاقتصاد (Gathering & Loot):** جمع خامات وأخشاب وأعشاب، ونظام غنائم قابل للتطوير (Crafting / Gear Tiers على غرار Albion).

---

## 5. التوافق مع الأصول المنجزة مسبقًا بالذكاء الاصطناعي (AI Asset Pipeline)

1. **الأتمتة المرئية لتقطيع الأوراق (`sprite_slicer.gd`):**
   - يعمل كـ `@tool` داخل محرر Godot دون برامج خارجية.
   - يستقبل `sprite_sheet (Texture2D)`, `columns`, `rows`, `fps`, `animation_name`, مع خيار `rebuild_now: bool`.
   - يولّد `AtlasTexture` و`SpriteFrames` تلقائيًا ويضبط وضع `Billboard` وتصفية الخامة (`Nearest` للبكسل أو `Linear` للرسم الناعم).
2. **ملفات التعريف القياسية (`metadata/*.tres` أو `.json`):**
   - توثيق أبعاد الإطار ونقطة الارتكاز (Pivot) وصندوق التصادم (Collision Offset) لكل أصل مُولّد مسبقًا بالذكاء الاصطناعي.
3. **معالجة اختلاف الأحجام والأنماط:**
   - توفير إعداد `pixel_size` و`scale_override` في `base_entity.gd` لموازنة أحجام الشخصيات والوحوش والعناصر البيئية بسهولة من Inspector.

---

## 6. ضوابط جودة التظليل (Shader Quality Controls)

1. **شيدر موحد للكيانات 2.5D (`sprite_lit_25d.gdshader`):**
   - يدعم تفاعل الـ `Sprite3D` مع إضاءة العالم (`DirectionalLight3D`) والظلال الخفيفة.
   - يتضمن خيارات مدمجة قابلة للتعديل من Inspector:
     - **Rim Light / Outline:** لإبراز الشخصية والوحوش عند التحديد أو القتال.
     - **Flash Effect:** وميض أبيض/أحمر عند تلقي الضرر.
     - **Dissolve / Fade:** تلاشي ناعم عند موت الوحوش أو خلف الجدران.
2. **مدير مستويات الجودة (`shader_quality_mgr.gd`):**
   - إعدادات جاهزة (Presets) قابلة للتبديل من الواجهة أو من إعدادات اللعبة:
     - **Low:** تعطيل الـ Rim Light والظلال المعقدة والضباب، تصفية بسيطة للأجهزة الضعيفة.
     - **Medium:** تفعيل إضاءة أساسية وتأثير الوميض فقط.
     - **High:** تفعيل Rim Light، Outline، الظلال الناعمة، وتأثيرات البيئة (الماء/الضباب).
     - **Ultra:** أعلى دقة للظلال والتأثيرات البصرية وإضاءة محيطية كاملة.

---

## 7. أتمتة فحص الجودة لأجل Codex (Automated Asset QA)

إنشاء سكربت **`res://scripts/tools/asset_qa_checker.gd`** يعمل كأداة `@tool` (أو سكربت Headless يُشغَّل قبل البناء) لفحص جميع الملفات داخل `res://assets/ai_spritesheets/` وإصدار تقرير واضح:
- **الأبعاد والشبكة:** التحقق من قابلية قسمة عرض الصورة وارتفاعها على `columns` و`rows` دون بكسلات مقتطعة.
- **الشفافية (Alpha Channel):** التأكد من وجود خلفية شفافة وعدم وجود إطارات سوداء أو بيضاء صلبة.
- **الإطارات الفارغة:** كشف أي إطار في الـ Sprite Sheet لا يحتوي على محتوى مرئي.
- **إعدادات الاستيراد (Import Settings):** التحقق من ضبط `Texture Filter` و`Mipmaps` و`Repeat` بما يتناسب مع نوع الأصل (شخصية أم خامة أرضية).
- **تقرير النتيجة:** طباعة ملخص واضح (Pass / Warning / Error) مع اسم الملف وسبب المشكلة وطريقة الإصلاح، وحفظ التقرير في `res://qa_report.json`.

---

## 8. خارطة الطريق المرحلية (Phased Roadmap)

| المرحلة | الهدف الرئيسي | المخرجات الأساسية |
| :--- | :--- | :--- |
| **1. التأسيس والبنية** | إنشاء مشروع Godot 4 وهيكلة المجلدات | `project.godot`، الكاميرا، الإضاءة، `net_abstraction.gd` |
| **2. خط الأصول وQA** | دمج AI Sprite Sheets وأتمتة الفحص | `sprite_slicer.gd` + `asset_qa_checker.gd` + أول أصل تجريبي |
| **3. النموذج الأولي (Prototype)** | شخصية واحدة + منطقة واحدة + وحش واحد | `base_entity.gd`، `player_controller.gd`، `monster_ai.gd` |
| **4. الشيدرات والجودة** | تحسين المظهر وإضافة Presets | `sprite_lit_25d.gdshader` + `shader_quality_mgr.gd` |
| **5. العالم والخريطة** | مناطق متعددة وخريطة استكشاف | `zone_manager.gd` + `minimap_controller.gd` |
| **6. Solo Leveling والمحتوى** | نظام المستوى والمهام والبوابات | `progression_system.gd` + `gate_dungeon_mgr.gd` + حفظ محلي |
| **7. التجهيز للمولتي بلاير** | اختبار فصل المنطق وتوسيع المحرر | `world_builder_lite.gd` + اختبارات مزامنة مستقبلية |

---

## 9. برومبتات جاهزة لنموذج Codex (Modular Codex Handoff Prompts)

### المهمة 1: التأسيس + خط الأصول + أتمتة الجودة (QA)
```text
أنت مطور ألعاب خبير في Godot 4 وGDScript.
المستخدم يعمل بأسلوب Vibe Coding ويفضل التحكم المرئي من Inspector عبر @tool و@export.
المشروع عبارة عن MMORPG بأسلوب Solo-First (عالم مفتوح بنظام مناطق شبيه بـ Albion وSkyrim + عناصر Solo Leveling).

المطلوب في المهمة الأولى:
1. أنشئ هيكل المجلدات: assets/ai_spritesheets, assets/shaders, assets/metadata, data/zones, scripts/core, scripts/world, scripts/entities, scripts/solo_leveling, scripts/tools, scripts/editor, scenes/entities, scenes/zones, scenes/ui.
2. اكتب res://scripts/tools/sprite_slicer.gd (@tool يمتد من AnimatedSprite3D) لتقطيع AI Sprite Sheets عبر AtlasTexture وSpriteFrames بمتغيرات @export (sprite_sheet, columns, rows, fps, animation_name, rebuild_now).
3. اكتب res://scripts/tools/asset_qa_checker.gd (@tool) لفحص جميع الصور في res://assets/ai_spritesheets/ والتحقق من: قابلية القسمة على الأعمدة والصفوف، وجود قناة ألفا شفافة، خلو الإطارات من الفراغ، وحفظ تقرير JSON في res://qa_report.json.
4. أضف تعليقات عربية وإنجليزية واضحة تشرح الاستخدام من Inspector.
```

### المهمة 2: الكيانات + Shader Quality Controls
```text
استكمل بناء المشروع في Godot 4:
1. اكتب res://scripts/entities/stats_component.gd وres://scripts/entities/base_entity.gd بمتغيرات @export واضحة (الاسم، النوع، HP, MP, ATK, DEF, SPD، السلوك، scale_override).
2. اكتب شيدر res://assets/shaders/sprite_lit_25d.gdshader مخصص لـ Sprite3D/AnimatedSprite3D يدعم Rim Light وHit Flash وDissolve.
3. اكتب res://scripts/tools/shader_quality_mgr.gd لإدارة Presets الجودة (Low / Medium / High / Ultra) وتطبيقها تلقائيًا على الشيدرات والإضاءة.
```

### المهمة 3: العالم المفتوح + الخريطة + Solo Leveling + طبقة Multiplayer-Ready
```text
استكمل الأنظمة الأساسية في Godot 4:
1. اكتب res://scripts/core/net_abstraction.gd كطبقة تجريدية لأوامر الحركة والقتال وجمع الغنائم (تعمل Solo حاليًا وجاهزة للربط مع RPC/Multiplayer لاحقًا).
2. اكتب res://scripts/world/zone_manager.gd لتحميل وتفريغ المناطق ديناميكيًا، وres://scripts/world/minimap_controller.gd مع Fog of War بسيط.
3. اكتب res://scripts/solo_leveling/progression_system.gd (المستوى، XP، توزيع نقاط الإحصائيات) وres://scripts/solo_leveling/gate_dungeon_mgr.gd لإدارة البوابات والأبراج المحصنة بمستويات خطورة (E إلى S).
```

---

## 10. قائمة التحقق الشاملة (Master Checklist)

- [ ] إنشاء هيكل المجلدات الكامل في Godot 4.
- [ ] اختبار `sprite_slicer.gd` على أول Sprite Sheet مولّد مسبقًا بالذكاء الاصطناعي.
- [ ] تشغيل `asset_qa_checker.gd` ومراجعة `qa_report.json`.
- [ ] بناء نموذج أولي (شخصية + وحش + منطقة واحدة) والتحقق من الحركة والتصادم.
- [ ] تفعيل `sprite_lit_25d.gdshader` واختبار مستويات الجودة (Low إلى Ultra).
- [ ] اختبار انتقال اللاعب بين منطقتين وتحديث الخريطة المصغرة.
- [ ] اختبار نظام المستويات (XP / Stats) وأول بوابة (Gate/Dungeon).
- [ ] التأكد من عزل أوامر اللعب داخل `net_abstraction.gd` استعدادًا للمولتي بلاير مستقبلًا.
