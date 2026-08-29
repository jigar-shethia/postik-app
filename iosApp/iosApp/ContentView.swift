import SwiftUI
import Shared

struct ContentView: View {
    var body: some View {
        VStack {
            Text(Greeting().message())
                .font(.title)
        }
        .padding()
    }
}

#Preview {
    ContentView()
}
