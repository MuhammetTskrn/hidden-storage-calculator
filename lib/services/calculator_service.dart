import 'package:flutter/foundation.dart';

class CalculatorLogic {
  static const String SECRET_CODE = '12*34/56=';
  
  String _currentInput = '';
  String _previousInput = '';
  String _operation = '';
  double _result = 0;
  bool _shouldResetDisplay = false;
  String _inputSequence = '';
  
  // History list to store calculation history
  List<String> _history = [];
  
  // Flag to prevent duplicate history entries
  bool _historyEntryAdded = false;
  
  String get displayValue => _currentInput.isEmpty ? '0' : _currentInput;
  String get expression => _previousInput + ' ' + _operation;
  
  // Getter for history
  List<String> get history => List.unmodifiable(_history);

  void inputDigit(String digit) {
    // Track input sequence for secret code detection
    _inputSequence += digit;
    debugPrint('inputDigit: digit=$digit, inputSequence=$_inputSequence');
    
    if (_shouldResetDisplay) {
      _currentInput = digit;
      _shouldResetDisplay = false;
    } else {
      if (_currentInput == '0' && digit != '.') {
        _currentInput = digit;
      } else if (_currentInput.length < 12) { // Limit input length
        _currentInput += digit;
      }
    }
  }

  void inputOperation(String op) {
    // Track input sequence for secret code detection
    // Map the display operators to the secret code operators
    String opChar = op;
    if (op == '×') opChar = '*';
    if (op == '÷') opChar = '/';
    if (op == '=') opChar = '=';  // Handle equals sign
    
    _inputSequence += opChar;
    debugPrint('inputOperation: op=$op, opChar=$opChar, inputSequence=$_inputSequence');
    
    if (_currentInput.isNotEmpty) {
      if (_previousInput.isNotEmpty && _operation.isNotEmpty && !_shouldResetDisplay) {
        debugPrint('Calling calculateResult from inputOperation');
        calculateResult();
      }
      _previousInput = _currentInput;
      _operation = op;
      _shouldResetDisplay = true;
      _historyEntryAdded = false; // Reset the flag when a new operation is entered
    } else if (_previousInput.isNotEmpty) {
      _operation = op;
      _historyEntryAdded = false; // Reset the flag when a new operation is entered
    }
  }

  void calculateResult() {
    debugPrint('calculateResult called, inputSequence=$_inputSequence');
    
    if (_previousInput.isEmpty || _operation.isEmpty) return;
    
    final prev = double.tryParse(_previousInput) ?? 0;
    final current = double.tryParse(_currentInput) ?? 0;
    
    // Save the calculation to history before computing result (only once per calculation)
    String calculation = '$_previousInput $_operation $_currentInput =';
    
    switch (_operation) {
      case '+':
        _result = prev + current;
        break;
      case '-':
        _result = prev - current;
        break;
      case '×':
        _result = prev * current;
        break;
      case '÷':
        _result = current != 0 ? prev / current : 0;
        break;
      default:
        _result = current;
    }
    
    // Format result to avoid unnecessary decimal places
    String formattedResult;
    if (_result == _result.toInt()) {
      formattedResult = _result.toInt().toString();
    } else {
      formattedResult = _result.toStringAsFixed(8).replaceAll(RegExp(r'0*$'), '').replaceAll(RegExp(r'\.$'), '');
    }
    
    // Add to history only if we haven't already added an entry for this calculation
    if (!_historyEntryAdded) {
      _history.add('$calculation $formattedResult');
      _historyEntryAdded = true;
    }
    
    _currentInput = formattedResult;
    _previousInput = '';
    _operation = '';
    _shouldResetDisplay = true;
  }

  void clear() {
    _currentInput = '';
    _previousInput = '';
    _operation = '';
    _result = 0;
    _shouldResetDisplay = false;
    _inputSequence = '';
    _historyEntryAdded = false; // Reset the flag
    debugPrint('clear: inputSequence=$_inputSequence');
  }

  void clearHistory() {
    _history.clear();
  }
  
  void deleteHistoryItem(int index) {
    if (index >= 0 && index < _history.length) {
      _history.removeAt(index);
    }
  }

  void toggleSign() {
    if (_currentInput.isNotEmpty && _currentInput != '0') {
      if (_currentInput.startsWith('-')) {
        _currentInput = _currentInput.substring(1);
      } else {
        _currentInput = '-$_currentInput';
      }
    }
  }

  void percentage() {
    if (_currentInput.isNotEmpty) {
      final value = double.tryParse(_currentInput) ?? 0;
      _currentInput = (value / 100).toString();
      _shouldResetDisplay = true;
      _historyEntryAdded = false; // Reset the flag
    }
  }

  void inputDecimal() {
    // Track input sequence for secret code detection
    _inputSequence += '.';
    debugPrint('inputDecimal: inputSequence=$_inputSequence');
    
    if (_shouldResetDisplay) {
      _currentInput = '0.';
      _shouldResetDisplay = false;
    } else if (!_currentInput.contains('.')) {
      _currentInput += '.';
    }
  }

  bool checkForSecretCode() {
    // Check if the input sequence matches the secret code exactly
    debugPrint('checkForSecretCode: inputSequence=$_inputSequence, secretCode=$SECRET_CODE, match=${_inputSequence == SECRET_CODE}');
    return _inputSequence == SECRET_CODE;
  }

  void resetSequence() {
    _inputSequence = '';
    _historyEntryAdded = false; // Reset the flag
    debugPrint('resetSequence: inputSequence=$_inputSequence');
  }
  
  @override
  String toString() {
    return 'CalculatorLogic(inputSequence: $_inputSequence, secretCode: $SECRET_CODE)';
  }
}