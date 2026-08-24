#!/data/data/com.termux/files/usr/bin/bash
set -e

ROOT="${1:-.}"
cd "$ROOT"

# Старые системы, которые текущая rooftop.tscn/project.godot больше не используют.
rm -f \
  bag_item_slot.gd bag_item_slot.gd.uid \
  cigarette_pack.gd cigarette_pack.gd.uid \
  pickup_item.gd pickup_item.gd.uid \
  waist_bag.gd waist_bag.gd.uid \
  inspectable_object.gd inspectable_object.gd.uid \
  gaze_text.gd gaze_text.gd.uid \
  ps1_style.gd ps1_style.gd.uid \
  ps1_post.gdshader ps1_post.gdshader.uid

# Старые промежуточные отчёты от патчей. На игру не влияют.
rm -f \
  АНИМАЦИИ_V2.txt ВАЖНО_ПРО_СБОРКУ.txt ДЕВУШКА_АНИМАЦИИ.txt \
  ДЕВУШКА_РОСТ.txt ДЕВУШКА_ШАГ1.txt ДИАЛОГИ_ДИСТАНЦИЯ_ФИКС.txt \
  ДИАЛОГИ_РЕПЛИКА_ФИКС.txt ДИАЛОГИ_ШАГ1.txt ИСПРАВЛЕНО_3.txt \
  ОБНОВЛЕНИЕ_PS1.txt ОБНОВЛЕНИЕ_PS1_2.txt ОБНОВЛЕНИЕ_ОСНОВА.txt \
  ОДНА_КОРОБКА.txt ПЕРВЫЙ_РАЗГОВОР.txt ПОВЕДЕНИЕ_ДЕВУШКИ_V1.txt \
  ПОСЛЕДНИЕ_ПРАВКИ.txt ПРАВКИ_2.txt ТОЛЬКО_ГОЛОВА.txt \
  ФИНАЛЬНЫЕ_ПРАВКИ_ПЕРЕД_ИГРОЙ.txt ЧТО_ИЗМЕНЕНО_КАМЕРА_СУМКИ.md \
  КАК_РАБОТАЕТ_ИНТЕРАКЦИЯ.md
rm -f '#U'*.md

echo "Старые неиспользуемые файлы удалены. Модели и текстуры не тронуты."

# Убираем четыре старых тестовых ресурса и шесть тестовых узлов, которые
# остались в rooftop.tscn на высоте около Y=0. Реальная крыша находится выше,
# поэтому эти узлы давно ничего полезного не делают.
if [ -f rooftop.tscn ]; then
  awk '
  BEGIN { skip = 0 }
  {
    if (skip) {
      if ($0 == "") { skip = 0; next }
      next
    }

    if ($0 == "[sub_resource type=\"BoxMesh\" id=\"BoxMesh_g7b7a\"]" ||
        $0 == "[sub_resource type=\"BoxShape3D\" id=\"BoxShape3D_g7b7a\"]" ||
        $0 == "[sub_resource type=\"BoxMesh\" id=\"BoxMesh_gyc6d\"]" ||
        $0 == "[sub_resource type=\"BoxShape3D\" id=\"BoxShape3D_gyc6d\"]" ||
        $0 ~ /^\[node name="floormesh" type="MeshInstance3D" parent="\."/ ||
        $0 ~ /^\[node name="StaticBody3D" type="StaticBody3D" parent="\."/ ||
        $0 ~ /^\[node name="CollisionShape3D" type="CollisionShape3D" parent="StaticBody3D"/ ||
        $0 ~ /^\[node name="MeshInstance3D" type="MeshInstance3D" parent="\."/ ||
        $0 ~ /^\[node name="StaticBody3D2" type="StaticBody3D" parent="\."/ ||
        $0 ~ /^\[node name="CollisionShape3D" type="CollisionShape3D" parent="StaticBody3D2"/) {
      skip = 1
      next
    }

    print
  }
  ' rooftop.tscn > rooftop.tscn.cleanup_tmp

  if grep -q '^\[node name="player" type="CharacterBody3D"' rooftop.tscn.cleanup_tmp &&
     grep -q '^\[node name="Girl" type="CharacterBody3D"' rooftop.tscn.cleanup_tmp &&
     grep -q '^\[node name="build_001"' rooftop.tscn.cleanup_tmp; then
    mv rooftop.tscn.cleanup_tmp rooftop.tscn
    echo "Старые тестовые кубы/пол удалены из rooftop.tscn."
  else
    rm -f rooftop.tscn.cleanup_tmp
    echo "rooftop.tscn не изменён: проверка безопасности не прошла." >&2
  fi
fi
