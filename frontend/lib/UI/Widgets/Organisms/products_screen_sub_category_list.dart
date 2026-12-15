import 'package:flutter/material.dart';

import '../../../app_colors.dart';

const subCategory = [
  "Milk",
  "Bread & Pav",
  "Butter & Cheese",
  "Paneer & Curd",
  "Eggs",
  "Oats",
  "Flakes & Cereals",
  "Vermicelli",
  "Peanut Butter",
  "Condensed Milk"
];

Widget buildSubCategory() {
  return ListView.builder(
    shrinkWrap: true,
    physics: const BouncingScrollPhysics(),
    itemBuilder: (BuildContext context, int index) {
      if (index == subCategory.length) {
        return const SizedBox(
          height: 50,
        );
      }

      return Container(
        margin: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          border: index == 1
              ? const Border(
                  right: BorderSide(
                    color: AppColors.emerald,
                    width: 3,
                  ),
                )
              : null,
        ),
        child: Column(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: AppColors.ivory,
              child: const Icon(
                Icons.local_grocery_store,
                color: Colors.black87,
                size: 20,
              ),
            ),
            Text(
              subCategory[index],
              textAlign: TextAlign.center,
            )
          ],
        ),
      );
    },
    itemCount: subCategory.length + 1,
  );
}