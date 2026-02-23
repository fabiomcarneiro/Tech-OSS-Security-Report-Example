import SwiftUI

struct ContentView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "iphone")
                .font(.system(size: 44))
                .foregroundStyle(.blue)

            Text("Sample iOS App")
                .font(.title2)
                .fontWeight(.semibold)

            Text("Dependencies are declared for scanning.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding()
    }
}
