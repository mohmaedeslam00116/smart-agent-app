# أسطورة التصنيف — وثيقة تصميم (game-docs)
## الفكرة
محاكاة حياة شوان هوان عربية: تُصنَّف F→SSS، وتعيش حياة كاملة، وتموت، وتتناسخ بكارما.
القصة يقودها اللاعب (ناشئة من أفعاله) فوق خلفية عالم: حضارة عالم علوي تفرز البشر وتحصد الناضجين. بلا آلهة.
## الأعمدة
1. كل حياة مختلفة (نشأة/جذر/سلالة/نظام).
2. عالم حي بذكاء مخصص: وكلاء بشخصيات، طوائف تتحارب، اقتصاد، شائعات.
3. اقتصاد موارد: أعشاب→حبوب→اختراق خطير بمحنة برق.
4. موت وتناسخ: كارما دائمة ووريث.
## الأنظمة (ملف لكل نظام)
engine/game_state, systems/{duels,characters,story_arcs,cultivation,emergent,world_ai,phase3,story_engine}
data/{events,events2,events3,chapters} — 356 حدثًا + 15 فصل خلفية.
## المهارات المستخدمة
router, rpg, save-systems, game-ui-ux, game-feel, dialogue-systems, procedural-gen,
performance-optimization, game-ai, visual-novel (سجل/نهايات), roguelike (ميتا كارما),
game-visuals (مشهد مرسوم + هوية Stitch), game-docs (هذه الوثيقة).
غير منطبقة: fps/platformer/unity/unreal/godot (محركات أخرى)، physics/camera (لا حركة حرة).
