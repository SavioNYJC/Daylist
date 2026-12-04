import 'package:material_ui/material_ui.dart';

enum _IconTone {
  blue,
  teal,
  green,
  coral,
  orange,
  purple,
  pink,
  amber,
  cyan,
  slate,
}

final Map<int, _IconTone> _iconTones = {
  Icons.event.codePoint: _IconTone.blue,
  Icons.event_note.codePoint: _IconTone.blue,
  Icons.event_busy_outlined.codePoint: _IconTone.coral,
  Icons.calendar_month.codePoint: _IconTone.blue,
  Icons.calendar_month_outlined.codePoint: _IconTone.blue,
  Icons.calendar_today.codePoint: _IconTone.blue,
  Icons.calendar_today_outlined.codePoint: _IconTone.blue,
  Icons.checklist.codePoint: _IconTone.teal,
  Icons.task_alt.codePoint: _IconTone.green,
  Icons.check.codePoint: _IconTone.green,
  Icons.check_circle_outline.codePoint: _IconTone.green,
  Icons.school.codePoint: _IconTone.purple,
  Icons.restaurant.codePoint: _IconTone.orange,
  Icons.lunch_dining.codePoint: _IconTone.orange,
  Icons.dinner_dining.codePoint: _IconTone.orange,
  Icons.local_cafe.codePoint: _IconTone.orange,
  Icons.coffee.codePoint: _IconTone.orange,
  Icons.icecream.codePoint: _IconTone.pink,
  Icons.directions_bus.codePoint: _IconTone.cyan,
  Icons.directions_car.codePoint: _IconTone.blue,
  Icons.directions_bike.codePoint: _IconTone.green,
  Icons.directions_walk.codePoint: _IconTone.teal,
  Icons.train.codePoint: _IconTone.cyan,
  Icons.flight.codePoint: _IconTone.blue,
  Icons.work.codePoint: _IconTone.blue,
  Icons.laptop.codePoint: _IconTone.blue,
  Icons.home.codePoint: _IconTone.orange,
  Icons.cleaning_services.codePoint: _IconTone.teal,
  Icons.local_grocery_store.codePoint: _IconTone.green,
  Icons.fitness_center.codePoint: _IconTone.green,
  Icons.self_improvement.codePoint: _IconTone.purple,
  Icons.shopping_cart.codePoint: _IconTone.orange,
  Icons.medical_services.codePoint: _IconTone.coral,
  Icons.book.codePoint: _IconTone.purple,
  Icons.movie.codePoint: _IconTone.purple,
  Icons.headphones.codePoint: _IconTone.purple,
  Icons.music_note.codePoint: _IconTone.pink,
  Icons.phone.codePoint: _IconTone.blue,
  Icons.email.codePoint: _IconTone.cyan,
  Icons.groups.codePoint: _IconTone.teal,
  Icons.pets.codePoint: _IconTone.green,
  Icons.cruelty_free.codePoint: _IconTone.green,
  Icons.emoji_nature.codePoint: _IconTone.green,
  Icons.local_florist.codePoint: _IconTone.pink,
  Icons.park.codePoint: _IconTone.green,
  Icons.favorite.codePoint: _IconTone.pink,
  Icons.star.codePoint: _IconTone.amber,
  Icons.alarm.codePoint: _IconTone.amber,
  Icons.sports_soccer.codePoint: _IconTone.green,
  Icons.sports_basketball.codePoint: _IconTone.orange,
  Icons.person.codePoint: _IconTone.blue,
  Icons.person_outline.codePoint: _IconTone.blue,
  Icons.face.codePoint: _IconTone.pink,
  Icons.sentiment_satisfied_alt.codePoint: _IconTone.amber,
  Icons.wb_sunny.codePoint: _IconTone.amber,
  Icons.nightlight_round.codePoint: _IconTone.purple,
  Icons.bolt.codePoint: _IconTone.amber,
  Icons.rocket_launch.codePoint: _IconTone.coral,
  Icons.palette.codePoint: _IconTone.purple,
  Icons.camera_alt.codePoint: _IconTone.pink,
  Icons.photo_library_outlined.codePoint: _IconTone.purple,
  Icons.code.codePoint: _IconTone.blue,
  Icons.settings_outlined.codePoint: _IconTone.purple,
  Icons.arrow_forward.codePoint: _IconTone.blue,
  Icons.chevron_left.codePoint: _IconTone.slate,
  Icons.chevron_right.codePoint: _IconTone.slate,
  Icons.close.codePoint: _IconTone.slate,
  Icons.location_on.codePoint: _IconTone.coral,
  Icons.location_pin.codePoint: _IconTone.coral,
  Icons.search.codePoint: _IconTone.cyan,
  Icons.skip_previous.codePoint: _IconTone.purple,
  Icons.skip_next.codePoint: _IconTone.cyan,
  Icons.edit.codePoint: _IconTone.orange,
  Icons.edit_outlined.codePoint: _IconTone.orange,
  Icons.delete.codePoint: _IconTone.coral,
  Icons.delete_outline.codePoint: _IconTone.coral,
  Icons.delete_forever_outlined.codePoint: _IconTone.coral,
  Icons.add.codePoint: _IconTone.teal,
  Icons.playlist_add.codePoint: _IconTone.blue,
  Icons.notifications_none.codePoint: _IconTone.amber,
  Icons.visibility_outlined.codePoint: _IconTone.blue,
  Icons.mark_email_read_outlined.codePoint: _IconTone.green,
  Icons.dark_mode_outlined.codePoint: _IconTone.purple,
  Icons.logout.codePoint: _IconTone.coral,
  Icons.error_outline.codePoint: _IconTone.coral,
  Icons.undo.codePoint: _IconTone.purple,
  Icons.access_time.codePoint: _IconTone.amber,
  Icons.build.codePoint: _IconTone.slate,
};

const _lightIconColors = [
  Color(0xFF3F67C8),
  Color(0xFF16867D),
  Color(0xFF37844F),
  Color(0xFFC65353),
  Color(0xFFB36A1E),
  Color(0xFF7253AF),
  Color(0xFFB0447B),
  Color(0xFF8C6500),
  Color(0xFF167D95),
  Color(0xFF546477),
];

const _darkIconColors = [
  Color(0xFFADC1FF),
  Color(0xFF81D4CA),
  Color(0xFF91D39E),
  Color(0xFFFF9E98),
  Color(0xFFFFC58C),
  Color(0xFFC6ABFF),
  Color(0xFFFF9BCB),
  Color(0xFFFFD56F),
  Color(0xFF83DCEB),
  Color(0xFFBCC7D4),
];

class AppIcon extends StatelessWidget {
  const AppIcon(
    this.icon, {
    super.key,
    this.size,
    this.color,
    this.semanticLabel,
  });

  final IconData icon;
  final double? size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final tone =
        _iconTones[icon.codePoint] ??
        _IconTone.values[icon.codePoint % _IconTone.values.length];
    final palette = isDarkMode ? _darkIconColors : _lightIconColors;

    return Icon(
      icon,
      size: size,
      color: color ?? palette[tone.index],
      semanticLabel: semanticLabel,
    );
  }
}
