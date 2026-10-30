import 'dart:ui';
import 'package:flutter/material.dart';

class DashboardScreen extends StatelessWidget {
const DashboardScreen({super.key});

@override
Widget build(BuildContext context) {
return Scaffold(
backgroundColor: Colors.black,
body: Stack(
children: [
Positioned.fill(
child: Image.asset(
'assets/background_skilltok.png',
fit: BoxFit.cover,
),
),

Positioned.fill(
child: Container(
color: Colors.black.withOpacity(0.78),
),
),

SafeArea(
child: Padding(
padding: const EdgeInsets.all(18),

child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [

const Text(
'Dashboard',
style: TextStyle(
color: Colors.white,
fontSize: 28,
fontWeight: FontWeight.bold,
),
),

const SizedBox(height: 25),

Row(
children: [

dashboardCard(
'Followers',
'12.5K',
Icons.people,
),

const SizedBox(width: 14),

dashboardCard(
'Likes',
'88K',
Icons.favorite,
),
],
),

const SizedBox(height: 14),

Row(
children: [

dashboardCard(
'Posts',
'120',
Icons.grid_view_rounded,
),

const SizedBox(width: 14),

dashboardCard(
'Views',
'900K',
Icons.bar_chart,
),
],
),
],
),
),
),
],
),
);
}

Widget dashboardCard(
    String title,
    String value,
    IconData icon,
    ) {

  return Expanded(
    child: Container(
      padding: const EdgeInsets.all(18),

      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(25),
        border: Border.all(
          color: Colors.white10,
        ),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          Icon(
            icon,
            color: const Color(0xff00F5A0),
            size: 30,
          ),

          const SizedBox(height: 18),

          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 5),

          Text(
            title,
            style: const TextStyle(
              color: Colors.grey,
              fontSize: 15,
            ),
          ),
        ],
      ),
    ),
  );
}
}
