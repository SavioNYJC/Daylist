import 'package:material_ui/material_ui.dart';

Route slideUpRoute(Widget page) {
  return PageRouteBuilder(
    transitionDuration: Duration(milliseconds: 350),
    reverseTransitionDuration: Duration(milliseconds: 350),
    pageBuilder: ((context, animation, secondaryAnimation) => page),
    transitionsBuilder: ((context, animation, secondaryAnimation, child) {
      const begin = Offset(0, 1);
      const end = Offset.zero;
      const curve = Curves.easeOut;

      var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));

      return SlideTransition(position: animation.drive(tween), child: child);
    }),
  );
}
