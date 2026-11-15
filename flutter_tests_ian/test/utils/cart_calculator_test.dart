import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tests_ian/utils/cart_calculator.dart';

void main() {
  group('CartCalculator unit tests', () {
    late CartCalculator cart;

    setUp(() {
      cart = CartCalculator();
    });

    test('Adding items increases the subtotal accurately', () {
      cart.addItem(10.0);
      cart.addItem(5.0, quantity: 3);

      expect(cart.subtotal, 25.0);
    });

    test('calculateTotal applies tax and discount correctly', () {
      cart.addItem(50.0, quantity: 2);

      final total = cart.calculateTotal(taxRate: 0.08, discount: 10.0);

      // (100 - 10) * 1.08 = 97.20
      expect(total, 97.20);
    });

    test('clearCart resets the subtotal to zero', () {
      cart.addItem(20.0, quantity: 2);

      cart.clearCart();

      expect(cart.subtotal, 0.0);
    });

    test('A negative price throws an ArgumentError', () {
      expect(() => cart.addItem(-5.0), throwsArgumentError);
    });
  });
}
