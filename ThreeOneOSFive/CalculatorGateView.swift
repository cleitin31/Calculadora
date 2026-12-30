import SwiftUI
import Foundation

struct CalculatorGateView: View {
    @State private var unlocked = false

    var body: some View {
        Group {
            if unlocked {
                ContentView()
            } else {
                CalculatorView {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        unlocked = true
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

private struct CalculatorView: View {
    private enum Operation: Equatable {
        case add, subtract, multiply, divide
    }

    private enum Key: Equatable {
        case digit(Int)
        case decimal
        case operation(Operation)
        case equals
        case percent
        case sign
        case clear
        case backspace
    }

    private enum ButtonRole {
        case number, utility, operation
    }

    @State private var display = "0"
    @State private var storedValue: Double?
    @State private var pendingOperation: Operation?
    @State private var waitingForOperand = false
    @State private var hasError = false
    @State private var secretSequence: [Operation] = []

    private let onUnlock: () -> Void
    private let gridSpacing: CGFloat = 9
    private let horizontalPadding: CGFloat = 17

    init(onUnlock: @escaping () -> Void) {
        self.onUnlock = onUnlock
    }

    var body: some View {
        GeometryReader { geometry in
            let availableWidth = geometry.size.width - (horizontalPadding * 2)
            let buttonSize = min((availableWidth - (gridSpacing * 3)) / 4, 88)

            ZStack {
                Color.black.ignoresSafeArea()

                VStack(spacing: 0) {
                    topBar

                    Spacer(minLength: 0)

                    HStack {
                        Spacer()
                        Text(display)
                            .font(.system(size: 76, weight: .regular, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.42)
                            .padding(.horizontal, 18)
                    }
                    .frame(height: 110)

                    Spacer(minLength: 15)

                    calculatorGrid(buttonSize: buttonSize)
                }
                .padding(.top, 8)
                .padding(.bottom, max(10, geometry.safeAreaInsets.bottom))
            }
        }
        .statusBarHidden(false)
    }

    private func calculatorGrid(buttonSize: CGFloat) -> some View {
        VStack(spacing: gridSpacing) {
            HStack(spacing: gridSpacing) {
                calculatorButton(.backspace, title: "⌫", role: .utility, buttonSize: buttonSize)
                calculatorButton(.clear, title: "AC", role: .utility, buttonSize: buttonSize)
                calculatorButton(.percent, title: "%", role: .utility, buttonSize: buttonSize)
                calculatorButton(.operation(.divide), title: "÷", role: .operation, buttonSize: buttonSize)
            }

            HStack(spacing: gridSpacing) {
                calculatorButton(.digit(7), title: "7", role: .number, buttonSize: buttonSize)
                calculatorButton(.digit(8), title: "8", role: .number, buttonSize: buttonSize)
                calculatorButton(.digit(9), title: "9", role: .number, buttonSize: buttonSize)
                calculatorButton(.operation(.multiply), title: "×", role: .operation, buttonSize: buttonSize)
            }

            HStack(spacing: gridSpacing) {
                calculatorButton(.digit(4), title: "4", role: .number, buttonSize: buttonSize)
                calculatorButton(.digit(5), title: "5", role: .number, buttonSize: buttonSize)
                calculatorButton(.digit(6), title: "6", role: .number, buttonSize: buttonSize)
                calculatorButton(.operation(.subtract), title: "−", role: .operation, buttonSize: buttonSize)
            }

            HStack(spacing: gridSpacing) {
                calculatorButton(.digit(1), title: "1", role: .number, buttonSize: buttonSize)
                calculatorButton(.digit(2), title: "2", role: .number, buttonSize: buttonSize)
                calculatorButton(.digit(3), title: "3", role: .number, buttonSize: buttonSize)
                calculatorButton(.operation(.add), title: "+", role: .operation, buttonSize: buttonSize)
            }

            HStack(spacing: gridSpacing) {
                calculatorButton(.sign, title: "+/−", role: .utility, buttonSize: buttonSize)
                calculatorButton(.digit(0), title: "0", role: .number, buttonSize: buttonSize)
                calculatorButton(.decimal, title: ",", role: .number, buttonSize: buttonSize)
                calculatorButton(.equals, title: "=", role: .operation, buttonSize: buttonSize)
            }
        }
        .frame(width: (buttonSize * 4) + (gridSpacing * 3))
        .padding(.horizontal, horizontalPadding)
    }

    private var topBar: some View {
        HStack {
            Circle()
                .fill(Color.white.opacity(0.09))
                .overlay(Circle().stroke(Color.white.opacity(0.13), lineWidth: 1))
                .frame(width: 58, height: 58)
                .overlay {
                    Image(systemName: "clock")
                        .font(.system(size: 25, weight: .medium))
                        .foregroundStyle(.white)
                }

            Spacer()

            Circle()
                .fill(Color.white.opacity(0.09))
                .overlay(Circle().stroke(Color.white.opacity(0.13), lineWidth: 1))
                .frame(width: 58, height: 58)
                .overlay {
                    Image(systemName: "calculator")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(.white)
                }
        }
        .padding(.horizontal, 20)
    }

    private func calculatorButton(_ key: Key, title: String, role: ButtonRole, buttonSize: CGFloat = 88) -> some View {
        Button {
            handle(key)
        } label: {
            Text(title)
                .font(.system(size: title.count > 2 ? 27 : 34, weight: .regular, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: buttonSize, height: buttonSize)
                .background(buttonBackground(for: role), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    private func buttonBackground(for role: ButtonRole) -> Color {
        switch role {
        case .number:
            return Color(red: 0.20, green: 0.20, blue: 0.20)
        case .utility:
            return Color(red: 0.38, green: 0.38, blue: 0.38)
        case .operation:
            return Color.orange
        }
    }

    private func handle(_ key: Key) {
        switch key {
        case .digit(let digit):
            secretSequence.removeAll()
            inputDigit(digit)
        case .decimal:
            secretSequence.removeAll()
            inputDecimal()
        case .operation(let operation):
            if operation == .add || operation == .subtract {
                secretSequence.append(operation)
                if Array(secretSequence.suffix(3)) == [.add, .add, .subtract] {
                    onUnlock()
                    return
                }
            } else {
                secretSequence.removeAll()
            }
            applyOperation(operation)
        case .equals:
            secretSequence.removeAll()
            calculateResult()
        case .percent:
            secretSequence.removeAll()
            applyPercent()
        case .sign:
            secretSequence.removeAll()
            toggleSign()
        case .clear:
            secretSequence.removeAll()
            clear()
        case .backspace:
            secretSequence.removeAll()
            backspace()
        }
    }

    private func inputDigit(_ digit: Int) {
        if hasError { clear() }
        if waitingForOperand {
            display = String(digit)
            waitingForOperand = false
            return
        }
        if display == "0" {
            display = String(digit)
        } else if display.count < 12 {
            display.append(String(digit))
        }
    }

    private func inputDecimal() {
        if hasError { clear() }
        if waitingForOperand {
            display = "0,"
            waitingForOperand = false
        } else if !display.contains(",") {
            display.append(",")
        }
    }

    private func applyOperation(_ operation: Operation) {
        guard !hasError else { return }
        let value = currentValue

        if let pending = pendingOperation, let stored = storedValue, !waitingForOperand {
            storedValue = perform(pending, stored, value)
        } else if storedValue == nil {
            storedValue = value
        }

        pendingOperation = operation
        waitingForOperand = true
    }

    private func calculateResult() {
        guard let operation = pendingOperation, let stored = storedValue else { return }
        let result = perform(operation, stored, currentValue)
        guard !hasError else { return }
        display = formatted(result)
        storedValue = nil
        pendingOperation = nil
        waitingForOperand = true
    }

    private func applyPercent() {
        guard !hasError else { return }
        display = formatted(currentValue / 100)
    }

    private func toggleSign() {
        guard display != "0", display != "0," else { return }
        display = display.hasPrefix("-") ? String(display.dropFirst()) : "-" + display
    }

    private func clear() {
        display = "0"
        storedValue = nil
        pendingOperation = nil
        waitingForOperand = false
        hasError = false
    }

    private func backspace() {
        guard !waitingForOperand, !hasError else { return }

        if display.count > 1 {
            display.removeLast()
            if display == "-" {
                display = "0"
            }
        } else {
            display = "0"
        }
    }

    private var currentValue: Double {
        Double(display.replacingOccurrences(of: ",", with: ".")) ?? 0
    }

    private func perform(_ operation: Operation, _ lhs: Double, _ rhs: Double) -> Double {
        let result: Double

        switch operation {
        case .add:
            result = lhs + rhs
        case .subtract:
            result = lhs - rhs
        case .multiply:
            result = lhs * rhs
        case .divide:
            guard rhs != 0 else {
                hasError = true
                display = "Erro"
                return 0
            }
            result = lhs / rhs
        }

        return result
    }

    private func formatted(_ value: Double) -> String {
        guard value.isFinite else { return "Erro" }

        if abs(value.rounded() - value) < 0.0000000001,
           value >= Double(Int64.min), value < Double(Int64.max) {
            return String(Int64(value.rounded()))
        }

        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "pt_BR")
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 10
        formatter.minimumFractionDigits = 0
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }
}
