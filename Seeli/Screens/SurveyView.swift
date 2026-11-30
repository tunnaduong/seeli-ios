import SwiftUI

/// Experiment survey shown once at day 3, 14 and 30 after sign-up.
/// Questions come from the server (GET /v1/survey/due), so wording can change without an app update.
struct SurveyQuestion: Decodable, Identifiable {
    struct Option: Decodable, Identifiable {
        var value: String
        var label: String
        var id: String { value }
    }
    var id: String
    var type: String          // scale | choice | multi | text
    var prompt: String
    var options: [Option]?
    var min: Int?
    var max: Int?
    var low: String?
    var high: String?
}

struct SurveyDue: Decodable {
    var milestone: Int?
    var questions: [SurveyQuestion]?
}

struct SurveyPayload: Identifiable {
    var id: Int
    var questions: [SurveyQuestion]
}

struct SurveyView: View {
    let payload: SurveyPayload
    @Environment(\.dismiss) private var dismiss
    @State private var answers: [String: Any] = [:]
    @State private var sending = false
    @State private var error: String?

    /// Scale and choice questions need an answer; text and multi-select may be left empty.
    private var complete: Bool {
        payload.questions.allSatisfy { q in
            switch q.type {
            case "text": return true
            case "multi": return true   // empty selection is a valid answer
            default: return answers[q.id] != nil
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    VStack(alignment: .leading, spacing: 8) {
                        EyeLogo(size: 28, color: .seeliGreen)
                        Text("Khảo sát \(payload.id) ngày")
                            .font(.system(size: 26, weight: .semibold)).foregroundStyle(Color.seeliInk)
                        Text("Giúp chúng mình hiểu SEELI đang thay đổi cách bạn nhìn thế giới như thế nào. Không có đáp án đúng hay sai.")
                            .font(.system(size: 14)).foregroundStyle(Color.seeliMuted)
                    }
                    .padding(.top, 36)

                    ForEach(Array(payload.questions.enumerated()), id: \.element.id) { index, q in
                        VStack(alignment: .leading, spacing: 12) {
                            Text("\(index + 1). \(q.prompt)")
                                .font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.seeliInk)
                                .fixedSize(horizontal: false, vertical: true)
                            input(for: q)
                        }
                    }

                    if let error {
                        Text(error).font(.system(size: 13)).foregroundStyle(.red)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 20)
            }
            Button(sending ? "Đang gửi…" : "Gửi") { Task { await submit() } }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!complete || sending)
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
        }
        .background(Color.seeliBG.ignoresSafeArea())
        .interactiveDismissDisabled(sending)
    }

    @ViewBuilder
    private func input(for q: SurveyQuestion) -> some View {
        switch q.type {
        case "scale":
            let lo = q.min ?? 1, hi = q.max ?? 5
            VStack(spacing: 6) {
                HStack(spacing: 8) {
                    ForEach(lo...hi, id: \.self) { n in
                        let selected = (answers[q.id] as? Int) == n
                        Button("\(n)") { answers[q.id] = n }
                            .font(.system(size: 16, weight: .medium))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(selected ? Color.seeliGreen : Color.seeliCard, in: RoundedRectangle(cornerRadius: 10))
                            .foregroundStyle(selected ? .white : Color.seeliInk)
                    }
                }
                HStack {
                    Text(q.low ?? "").font(.system(size: 12)).foregroundStyle(Color.seeliMuted)
                    Spacer()
                    Text(q.high ?? "").font(.system(size: 12)).foregroundStyle(Color.seeliMuted)
                }
            }
        case "choice":
            ForEach(q.options ?? []) { o in
                optionRow(o.label, selected: (answers[q.id] as? String) == o.value) { answers[q.id] = o.value }
            }
        case "multi":
            ForEach(q.options ?? []) { o in
                let current = (answers[q.id] as? [String]) ?? []
                optionRow(o.label, selected: current.contains(o.value)) {
                    var next = current
                    if let i = next.firstIndex(of: o.value) { next.remove(at: i) } else { next.append(o.value) }
                    answers[q.id] = next
                }
            }
        default:
            TextField("Viết ở đây (không bắt buộc)", text: Binding(
                get: { (answers[q.id] as? String) ?? "" },
                set: { answers[q.id] = String($0.prefix(1000)) }
            ), axis: .vertical)
            .lineLimit(3...8)
            .padding(12)
            .background(Color.seeliCard, in: RoundedRectangle(cornerRadius: 10))
        }
    }

    private func optionRow(_ label: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selected ? Color.seeliGreen : Color.seeliMuted)
                Text(label).font(.system(size: 15)).foregroundStyle(Color.seeliInk)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.seeliCard, in: RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
    }

    private func submit() async {
        sending = true
        error = nil
        defer { sending = false }
        var body: [String: Any] = [:]
        for q in payload.questions where answers[q.id] == nil {
            let empty: Any = q.type == "multi" ? [String]() : ""
            body[q.id] = empty
        }
        for (k, v) in answers { body[k] = v }
        do {
            try await APIClient.shared.request("POST", "survey/\(payload.id)", body: ["answers": body])
            dismiss()
        } catch {
            self.error = "Chưa gửi được. Bạn thử lại sau nhé."
        }
    }
}
