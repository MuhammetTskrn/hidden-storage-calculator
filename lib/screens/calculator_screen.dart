import 'package:flutter/material.dart';
import 'package:hesap_makinesi/services/calculator_service.dart';
import 'package:hesap_makinesi/services/vault_service.dart';
import 'package:hesap_makinesi/screens/vault_screen.dart';
import 'package:hesap_makinesi/screens/history_screen.dart';

class CalculatorScreen extends StatefulWidget {
  const CalculatorScreen({super.key});

  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends State<CalculatorScreen> {
  final CalculatorLogic _calculator = CalculatorLogic();
  final VaultService _vaultService = VaultService();

  @override
  void initState() {
    super.initState();
    _initializeVault();
  }

  Future<void> _initializeVault() async {
    await _vaultService.init();
    // Always start with calculator screen
    if (_vaultService.isVaultUnlocked) {
      await _vaultService.lockVault();
    }
  }

  void _onButtonPressed(String buttonText) {
    debugPrint('Button pressed: $buttonText');
    setState(() {
      switch (buttonText) {
        case 'AC':
          _calculator.clear();
          break;
        case '+/-':
          _calculator.toggleSign();
          break;
        case '%':
          _calculator.percentage();
          break;
        case '=':
          // Add the '=' to the sequence for secret code detection
          _calculator.inputOperation('=');
          // Don't call calculateResult() directly as inputOperation('=') already calls it
          // Check for secret code
          debugPrint('Checking for secret code...');
          if (_calculator.checkForSecretCode()) {
            debugPrint('Secret code detected! Navigating to vault...');
            _navigateToVault();
          } else {
            debugPrint('Secret code not detected.');
          }
          break;
        case '.':
          _calculator.inputDecimal();
          break;
        case '+':
        case '-':
        case '×':
        case '÷':
          _calculator.inputOperation(buttonText);
          break;
        default:
          // Number buttons
          _calculator.inputDigit(buttonText);
      }
    });
  }

  Future<void> _navigateToVault() async {
    // Unlock the vault and navigate to it
    await _vaultService.unlockVault();
    if (!mounted) return;
    
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const VaultScreen()),
    ).then((_) {
      // Reset calculator when returning from vault
      setState(() {
        _calculator.clear();
        _calculator.resetSequence();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    
    return Scaffold(
      body: Column(
        children: [
          // Display Area
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(24),
              alignment: Alignment.bottomRight,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // Add history button
                  Align(
                    alignment: Alignment.topRight,
                    child: IconButton(
                      icon: Icon(Icons.history, color: theme.textTheme.bodySmall?.color),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => HistoryScreen(calculator: _calculator),
                          ),
                        );
                      },
                    ),
                  ),
                  Text(
                    _calculator.expression,
                    style: TextStyle(
                      fontSize: 24,
                      color: theme.textTheme.bodySmall?.color,
                      fontFamily: 'RobotoMono',
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _calculator.displayValue,
                    style: TextStyle(
                      fontSize: 48,
                      fontWeight: FontWeight.bold,
                      color: theme.textTheme.bodyLarge?.color,
                      fontFamily: 'RobotoMono',
                    ),
                    textAlign: TextAlign.right,
                  ),
                ],
              ),
            ),
          ),
          
          // Keypad
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              children: [
                _buildButtonRow([
                  _buildButton('AC', isOperator: true, isSecondary: true),
                  _buildButton('+/-', isOperator: true, isSecondary: true),
                  _buildButton('%', isOperator: true, isSecondary: true),
                  _buildButton('÷', isOperator: true),
                ]),
                _buildButtonRow([
                  _buildButton('7'),
                  _buildButton('8'),
                  _buildButton('9'),
                  _buildButton('×', isOperator: true),
                ]),
                _buildButtonRow([
                  _buildButton('4'),
                  _buildButton('5'),
                  _buildButton('6'),
                  _buildButton('-', isOperator: true),
                ]),
                _buildButtonRow([
                  _buildButton('1'),
                  _buildButton('2'),
                  _buildButton('3'),
                  _buildButton('+', isOperator: true),
                ]),
                _buildButtonRow([
                  _buildButton('0', isZero: true),
                  _buildButton('.'),
                  _buildButton('=', isOperator: true, isPrimary: true),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildButtonRow(List<Widget> buttons) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: buttons,
      ),
    );
  }

  Widget _buildButton(
    String text, {
    bool isOperator = false,
    bool isPrimary = false,
    bool isSecondary = false,
    bool isZero = false,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    
    Color backgroundColor;
    Color textColor;
    
    if (isPrimary) {
      // Equals button
      backgroundColor = const Color(0xFF13B9A5);
      textColor = Colors.white;
    } else if (isOperator) {
      // Operator buttons (+, -, ×, ÷)
      backgroundColor = isDark ? const Color(0xFF424242) : const Color(0xFF9E9E9E);
      textColor = isDark ? Colors.white : const Color(0xFF212121);
    } else if (isSecondary) {
      // AC, +/-, % buttons
      backgroundColor = isDark ? const Color(0xFF2C2C2C) : const Color(0xFFEEEEEE);
      textColor = isDark ? Colors.white : const Color(0xFF212121);
    } else {
      // Number buttons
      backgroundColor = isDark ? const Color(0xFF3A3A3A) : const Color(0xFFF5F5F5);
      textColor = isDark ? Colors.white : const Color(0xFF212121);
    }
    
    return GestureDetector(
      onTap: () => _onButtonPressed(text),
      child: Container(
        width: isZero ? 160 : 72,
        height: 72,
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: (isDark ? Colors.white : Colors.black).withOpacity(0.1),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          text,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: textColor,
            fontFamily: 'RobotoMono',
          ),
        ),
      ),
    );
  }
}