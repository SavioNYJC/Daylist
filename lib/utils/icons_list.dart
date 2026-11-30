import 'package:material_ui/material_ui.dart';

const List<IconData> availableEventIcons = [
  Icons.event,
  Icons.calendar_month,
  Icons.checklist,
  Icons.task_alt,
  Icons.check_circle_outline,
  Icons.school,
  Icons.restaurant,
  Icons.lunch_dining,
  Icons.dinner_dining,
  Icons.local_cafe,
  Icons.directions_bus,
  Icons.directions_car,
  Icons.directions_bike,
  Icons.directions_walk,
  Icons.train,
  Icons.flight,
  Icons.work,
  Icons.laptop,
  Icons.home,
  Icons.cleaning_services,
  Icons.local_grocery_store,
  Icons.fitness_center,
  Icons.self_improvement,
  Icons.shopping_cart,
  Icons.medical_services,
  Icons.book,
  Icons.movie,
  Icons.headphones,
  Icons.music_note,
  Icons.phone,
  Icons.email,
  Icons.groups,
  Icons.pets,
  Icons.favorite,
  Icons.star,
  Icons.alarm,
  Icons.sports_soccer,
];

IconData eventIconForCodepoint(int? codepoint) {
  if (codepoint == null) return Icons.event_note;
  return availableEventIcons.firstWhere(
    (icon) => icon.codePoint == codepoint,
    orElse: () => Icons.event_note,
  );
}
