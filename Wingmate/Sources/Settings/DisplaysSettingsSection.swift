import SwiftUI

/// Settings › General › Displays: each external monitor's brightness, name and control (spec H-13).
struct DisplaysSettingsSection: View {
    @Bindable var displays = ExternalDisplays.shared

    var body: some View {
        Section {
            ForEach(displays.monitors) { monitor in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        TextField("Name", text: Binding(get: { monitor.name }, set: { displays.rename(monitor.id, to: $0) }))
                            .textFieldStyle(.plain)
                        Spacer()
                        Text(monitor.control.title).font(.caption).foregroundStyle(.secondary)
                    }
                    Slider(value: Binding(get: { monitor.brightness }, set: { displays.setBrightness($0, of: monitor.id) }), in: 0...1)
                        .disabled(monitor.control == .none)
                }
            }
            Toggle("Dim with software when hardware control is missing", isOn: $displays.dimsWithSoftware)
        } header: {
            Text("Displays")
        } footer: {
            Text(displays.monitors.isEmpty
                ? "No external monitor is connected."
                : "The brightness keys set the display under the pointer. External monitors are set over DDC where they "
                    + "allow it; the volume keys then also set a monitor's own speakers.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
