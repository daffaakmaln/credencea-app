import 'package:flutter/material.dart';

void main() {
runApp(const FigmaToCodeApp());
}

class FigmaToCodeApp extends StatelessWidget {
const FigmaToCodeApp({super.key});

@override
Widget build(BuildContext context) {
return MaterialApp(
theme: ThemeData.dark().copyWith(
scaffoldBackgroundColor: const Color.fromARGB(255, 18, 32, 47),
),
home: Scaffold(
body: ListView(children: [
Frontpage(),
]),
),
);
}
}

class Frontpage extends StatelessWidget {
@override
Widget build(BuildContext context) {
return Column(
children: [
Container(
width: 390,
height: 844,
clipBehavior: Clip.antiAlias,
decoration: ShapeDecoration(
gradient: LinearGradient(
begin: Alignment(0.50, -0.00),
end: Alignment(0.50, 1.00),
colors: [Colors.white, const Color(0xFFC5F2FD)],
),
shape: RoundedRectangleBorder(
side: BorderSide(
width: 10,
strokeAlign: BorderSide.strokeAlignOutside,
color: const Color(0xFF828387),
),
borderRadius: BorderRadius.circular(45),
),
),
child: Stack(
children: [
Positioned(
left: 34,
top: 299,
child: Container(
width: 322,
height: 122,
decoration: BoxDecoration(
image: DecorationImage(
image: NetworkImage("https://placehold.co/322x122"),
fit: BoxFit.cover,
),
),
),
),
Positioned(
left: 34,
top: 503,
child: Container(
width: 322,
height: 42,
padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 12),
decoration: ShapeDecoration(
color: Colors.white,
shape: RoundedRectangleBorder(
side: BorderSide(
width: 2,
strokeAlign: BorderSide.strokeAlignCenter,
color: const Color(0xFF828387),
),
borderRadius: BorderRadius.circular(10),
),
),
child: Row(
mainAxisSize: MainAxisSize.min,
mainAxisAlignment: MainAxisAlignment.center,
crossAxisAlignment: CrossAxisAlignment.center,
spacing: 10,
children: [
SizedBox(
width: 273,
child: Text(
'Sign Up',
textAlign: TextAlign.center,
style: TextStyle(
color: const Color(0xFF828387),
fontSize: 16,
fontFamily: 'Inter',
fontWeight: FontWeight.w500,
height: 1.50,
),
),
),
],
),
),
),
Positioned(
left: 34,
top: 441,
child: Container(
width: 322,
height: 42,
padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 12),
decoration: ShapeDecoration(
color: const Color(0xFF38BCDD),
shape: RoundedRectangleBorder(
borderRadius: BorderRadius.circular(10),
),
shadows: [
BoxShadow(
color: Color(0x3F000000),
blurRadius: 5,
offset: Offset(1, 3),
spreadRadius: 0,
)BoxShadow(
color: Color(0x7FFFFFFF),
blurRadius: 5,
offset: Offset(-3, -4),
spreadRadius: 0,
)BoxShadow(
color: Color(0x7FFFFFFF),
blurRadius: 4,
offset: Offset(-3, -2),
spreadRadius: 0,
)
],
),
child: Row(
mainAxisSize: MainAxisSize.min,
mainAxisAlignment: MainAxisAlignment.center,
crossAxisAlignment: CrossAxisAlignment.center,
spacing: 10,
children: [
SizedBox(
width: 273,
child: Text(
'Sign In',
textAlign: TextAlign.center,
style: TextStyle(
color: Colors.white,
fontSize: 16,
fontFamily: 'Inter',
fontWeight: FontWeight.w500,
height: 1.50,
),
),
),
],
),
),
),
],
),
),
],
);
}
}
