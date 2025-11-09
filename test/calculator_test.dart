import 'package:flutter_test/flutter_test.dart';
import 'package:stitch_main_calculator/services/calculator_service.dart';
import 'package:stitch_main_calculator/models/vault_item.dart';

void main() {
  group('CalculatorLogic', () {
    late CalculatorLogic calculator;

    setUp(() {
      calculator = CalculatorLogic();
    });

    test('should handle basic digit input', () {
      calculator.inputDigit('1');
      calculator.inputDigit('2');
      expect(calculator.displayValue, '12');
    });

    test('should handle decimal input', () {
      calculator.inputDigit('1');
      calculator.inputDecimal();
      calculator.inputDigit('5');
      expect(calculator.displayValue, '1.5');
    });

    test('should handle addition', () {
      calculator.inputDigit('1');
      calculator.inputDigit('0');
      calculator.inputOperation('+');
      calculator.inputDigit('5');
      calculator.calculateResult();
      expect(calculator.displayValue, '15');
    });

    test('should handle subtraction', () {
      calculator.inputDigit('1');
      calculator.inputDigit('0');
      calculator.inputOperation('-');
      calculator.inputDigit('5');
      calculator.calculateResult();
      expect(calculator.displayValue, '5');
    });

    test('should handle multiplication', () {
      calculator.inputDigit('1');
      calculator.inputDigit('0');
      calculator.inputOperation('×');
      calculator.inputDigit('5');
      calculator.calculateResult();
      expect(calculator.displayValue, '50');
    });

    test('should handle division', () {
      calculator.inputDigit('1');
      calculator.inputDigit('0');
      calculator.inputOperation('÷');
      calculator.inputDigit('5');
      calculator.calculateResult();
      expect(calculator.displayValue, '2');
    });

    test('should detect secret code sequence', () {
      // Simulate entering 12 * 34 / 56 =
      calculator.inputDigit('1');
      calculator.inputDigit('2');
      calculator.inputOperation('×');
      calculator.inputDigit('3');
      calculator.inputDigit('4');
      calculator.inputOperation('÷');
      calculator.inputDigit('5');
      calculator.inputDigit('6');
      calculator.calculateResult();
      
      // This should trigger the secret code detection
      expect(calculator.checkForSecretCode(), true);
    });

    test('should clear calculator', () {
      calculator.inputDigit('1');
      calculator.inputDigit('2');
      calculator.clear();
      expect(calculator.displayValue, '0');
    });
  });

  group('VaultItem', () {
    test('should create vault item correctly', () {
      final now = DateTime.now();
      final item = VaultItem(
        id: 'test123',
        name: 'Test Folder',
        createdAt: now,
        modifiedAt: now,
        type: VaultItemType.folder,
      );

      expect(item.id, 'test123');
      expect(item.name, 'Test Folder');
      expect(item.type, VaultItemType.folder);
    });

    test('should convert to and from JSON', () {
      final now = DateTime.now();
      final item = VaultItem(
        id: 'test123',
        name: 'Test Folder',
        createdAt: now,
        modifiedAt: now,
        type: VaultItemType.folder,
      );

      final json = item.toJson();
      final itemFromJson = VaultItem.fromJson(json);

      expect(itemFromJson.id, item.id);
      expect(itemFromJson.name, item.name);
      expect(itemFromJson.type, item.type);
    });
  });
}