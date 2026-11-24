import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';

import '../../../app_colors.dart';

Widget buildAddToCartButton() {
  return InkWell(
    splashColor: AppColors.emerald,
    onTap: () {
      Fluttertoast.showToast(
        msg: 'Product Added To Cart',
        backgroundColor: Colors.white,
        textColor: AppColors.headingColor,
        gravity: ToastGravity.BOTTOM,
      );
    },
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 2),
      decoration: BoxDecoration(
          color: AppColors.emerald.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10.0),
          border: Border.all(
            width: 1,
            color: AppColors.emerald,
          )),
      child: const Text(
        "Add",
        style: TextStyle(
          fontSize: 15,
          color: AppColors.emerald,
        ),
      ),
    ),
  );
}

// TextButton(
//     onPressed: () {
//       print("NAVIGATING TO PRODUCT DESCRIPTION");
//     },
//     style: TextButton.styleFrom(
//       padding: const EdgeInsets.symmetric(
//         vertical: 0,
//       ),
//       shape: RoundedRectangleBorder(
//         borderRadius: BorderRadius.circular(10),
//         side: const BorderSide(
//           color: AppColors.emerald,
//           width: 1,
//         ),
//       ),
//       foregroundColor: AppColors.emerald,
//       backgroundColor: AppColors.emerald.withOpacity(0.10),
//     ),
//   ,
//   )
