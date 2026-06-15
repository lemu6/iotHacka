import SwiftUI
import Charts
import Foundation
import Combine

// MARK: - ViewModel

class SensorViewModel: ObservableObject {
    @Published var umidade = 0
    @Published var historico: [Int] = []

    private var webSocketTask: URLSessionWebSocketTask?

    // ⚠️ Troque pelo IP que aparecer no Serial Monitor
    func conectar(ip: String) {
        let url = URL(string: "ws://\(ip):81")!
        webSocketTask = URLSession.shared.webSocketTask(with: url)
        webSocketTask?.resume()
        receber()
    }

    private func receber() {
        webSocketTask?.receive { [weak self] result in
            switch result {
            case .success(let message):
                switch message {
                case .string(let texto):
                    if let data = texto.data(using: .utf8),
                       let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                        DispatchQueue.main.async {
                            let valor = json["umidade"] as? Int ?? 0
                            // O sensor retorna 0-1023, convertemos para %
                            let porcentagem = Int((1.0 - Double(valor) / 1023.0) * 100)
                            self?.umidade = porcentagem
                            self?.historico.append(porcentagem)
                            if self?.historico.count ?? 0 > 30 {
                                self?.historico.removeFirst()
                            }
                        }
                    }
                default:
                    break
                }
            case .failure(let erro):
                print("Erro: \(erro)")
            }
            self?.receber()
        }
    }
}

// MARK: - Content View

struct ContentView: View {
    @StateObject private var vm = SensorViewModel()
    @State private var showChart = false
    @State private var ip = "192.168.128.99" // <- troque pelo IP do NodeMCU

    var emoji: String {
        if vm.umidade < 30 { return "😢" }
        else if vm.umidade < 60 { return "🙂" }
        else { return "😄" }
    }

    var cor: Color {
        if vm.umidade < 30 { return .red }
        else if vm.umidade < 60 { return .yellow }
        else { return .blue }
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 24) {

                // Emoji da planta
                VStack(spacing: 4) {
                    Text("🌿")
                        .font(.system(size: 80))
                    Text(emoji)
                        .font(.system(size: 40))
                }

                // Porcentagem
                Text("\(vm.umidade)%")
                    .font(.system(size: 48, weight: .bold))
                    .foregroundStyle(cor)

                // Barra de umidade
                GeometryReader { geo in
                    ZStack(alignment: .bottom) {
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.gray.opacity(0.3), lineWidth: 2)
                            .frame(width: 120, height: 200)

                        RoundedRectangle(cornerRadius: 10)
                            .fill(cor)
                            .frame(width: 116, height: max(4, CGFloat(vm.umidade) / 100 * 196))
                            .animation(.spring(), value: vm.umidade)
                    }
                    .frame(maxWidth: .infinity)
                }
                .frame(height: 200)

                // Botão gráfico
                NavigationLink(destination: ChartView(historico: vm.historico)) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.system(size: 24))
                        .foregroundStyle(.white)
                        .padding()
                        .background(Color.orange, in: RoundedRectangle(cornerRadius: 12))
                }
            }
            .padding()
            .navigationTitle("IoT Planta")
            .onAppear {
                vm.conectar(ip: ip)
            }
        }
    }
}

// MARK: - Chart View

struct ChartView: View {
    let historico: [Int]

    var body: some View {
        VStack {
            if historico.isEmpty {
                Text("Sem dados ainda...")
                    .foregroundStyle(.secondary)
            } else {
                Chart {
                    ForEach(historico.indices, id: \.self) { i in
                        LineMark(
                            x: .value("Tempo", i),
                            y: .value("Umidade", historico[i])
                        )
                        .foregroundStyle(.blue)
                    }
                }
                .padding()
            }
        }
        .navigationTitle("Histórico")
    }
}

#Preview {
    ContentView()
}
