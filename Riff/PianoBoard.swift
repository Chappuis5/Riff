import AppKit
import CoreMIDI
import SwiftUI

// CoreMIDI delivers converted MIDI 1.0 UMPs off the main thread.
final class NoteSink: @unchecked Sendable {
  let dispatch: @MainActor (Int, Int) -> Void
  init(_ dispatch: @escaping @MainActor (Int, Int) -> Void) { self.dispatch = dispatch }
  func read(_ events: UnsafePointer<MIDIEventList>) {
    withExtendedLifetime(self) {
      MIDIEventListForEachEvent(
        events,
        { context, _, msg in
          guard let context, msg.type.rawValue == 2 else { return }
          let cv = msg.channelVoice1
          guard cv.status.rawValue == 9 || cv.status.rawValue == 8 else { return }
          let pitch = Int(cv.note.number)
          let velocity = cv.status.rawValue == 9 ? Int(cv.note.velocity) : 0
          let sink = Unmanaged<NoteSink>.fromOpaque(context).takeUnretainedValue()
          DispatchQueue.main.async { sink.dispatch(pitch, velocity) }
        }, Unmanaged.passUnretained(self).toOpaque())
    }
  }
}

struct KeyCapture: NSViewRepresentable {
  var tapOnly = false
  var shift = 0
  var callback: (Int, Int) -> Void
  func makeNSView(context: Context) -> Receiver { Receiver() }
  func updateNSView(_ view: Receiver, context: Context) {
    view.callback = callback
    view.tapOnly = tapOnly
    view.shift = shift
  }
  static func dismantleNSView(_ view: Receiver, coordinator: ()) { view.detach() }
  final class Receiver: NSView {
    var shift = 0
    var callback: ((Int, Int) -> Void)?
    var tapOnly = false
    private var monitor: Any?
    private var client = MIDIClientRef()
    private var port = MIDIPortRef()
    private var sources = Set<MIDIEndpointRef>()
    private var focused: Bool {
      guard let window, window.isKeyWindow, window.attachedSheet == nil,
        !(window.firstResponder is NSTextView)
      else { return false }
      return true
    }
    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      detach()
      guard window != nil else { return }
      monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { [weak self] e in
        guard let self, self.focused, e.window == self.window,
          e.modifierFlags.intersection([.command, .option, .control]).isEmpty
        else { return e }
        let key: Int
        if self.tapOnly {
          guard e.keyCode == 49 else { return e }
          key = 60
        } else {
          guard let i = PianoKey.codes.firstIndex(of: e.keyCode) else { return e }
          key = 48 + i + self.shift
        }
        if !e.isARepeat { self.callback?(key, e.type == .keyDown ? 76 : 0) }
        return nil
      }
      guard
        MIDIClientCreateWithBlock(
          "Riff" as CFString, &client,
          { [weak self] _ in
            DispatchQueue.main.async { self?.connect() }
          }) == noErr
      else { return }
      let sink = NoteSink { [weak self] key, velocity in
        guard let self, self.port != 0, self.focused else { return }
        self.callback?(key, velocity)
      }
      guard
        MIDIInputPortCreateWithProtocol(
          client, "Riff · Entrée" as CFString, ._1_0, &port,
          { list, _ in
            sink.read(list)
          }) == noErr
      else { return }
      connect()
    }
    private func connect() {
      guard port != 0 else { return }
      let devices = Set((0..<MIDIGetNumberOfSources()).map { MIDIGetSource($0) }.filter { $0 != 0 })
      sources.formIntersection(devices)
      for device in devices.subtracting(sources) {
        if MIDIPortConnectSource(port, device, nil) == noErr { sources.insert(device) }
      }
    }
    func detach() {
      if let monitor { NSEvent.removeMonitor(monitor) }
      monitor = nil
      if port != 0 {
        MIDIPortDispose(port)
        port = 0
      }
      if client != 0 {
        MIDIClientDispose(client)
        client = 0
      }
      sources.removeAll()
    }
  }
}

struct PianoBoard: View {
  var range = 48...72
  var shift = 0
  var lit: Set<Int> = []
  var color: Color = .mintTone
  var labels = true
  var accept = true
  var note: (Int) -> Void

  @State private var down = Set<Int>()
  @State private var mouse: Int?
  @State private var audio: PianoVoices?
  @State private var audioError = false

  private func key(_ n: Int, _ velocity: Int) {
    if velocity == 0 {
      down.remove(n)
      audio?.release(n)
      return
    }
    guard accept, (21...108).contains(n) else { return }
    down.insert(n)
    note(n)
    if audio == nil { audio = PianoVoices() }
    do { try audio?.press(n, velocity: velocity) } catch { audioError = true }
  }
  private func reset() {
    down.removeAll()
    mouse = nil
    audio?.stop()
  }
  var body: some View {
    GeometryReader { geo in
      let whites = range.filter { !PianoKey.black($0) }
      let width = geo.size.width / CGFloat(whites.count)
      let height = geo.size.height
      let blacks = range.filter(PianoKey.black)
      ZStack(alignment: .topLeading) {
        HStack(spacing: 0) {
          ForEach(whites, id: \.self) { n in
            keycap(n, black: false).frame(width: width, height: height)
          }
        }
        ForEach(blacks, id: \.self) { n in
          let pivot = CGFloat(whites.firstIndex(of: n + 1) ?? 0) * width
          keycap(n, black: true).frame(width: width * 0.63, height: height * 0.59)
            .offset(x: pivot - width * 0.315).shadow(color: .black.opacity(0.3), radius: 2, y: 4)
        }
      }
      .contentShape(Rectangle())
      .gesture(
        DragGesture(minimumDistance: 0).onChanged { event in
          let p = event.location
          let index = min(max(0, Int(p.x / max(1, width))), whites.count - 1)
          var n = whites[index]
          if p.y < height * 0.59 {
            let center = Int((p.x / max(1, width)).rounded())
            if whites.indices.contains(center), abs(p.x - CGFloat(center) * width) < width * 0.315,
              blacks.contains(whites[center] - 1)
            {
              n = whites[center] - 1
            }
          }
          if n != mouse {
            if let mouse { key(mouse, 0) }
            key(n, 76)
            mouse = n
          }
        }.onEnded { _ in
          if let mouse { key(mouse, 0) }
          mouse = nil
        }
      )
      .background(KeyCapture(shift: shift, callback: key).frame(width: 0, height: 0))
    }
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification))
    { _ in reset() }
    .onChange(of: shift) { reset() }
    .onDisappear { reset() }
    .overlay(alignment: .top) {
      if audioError { Text("Sortie audio indisponible").padding(6).background(Color.base) }
    }
  }
  private func keycap(_ n: Int, black: Bool) -> some View {
    let active = down.contains(n)
    let marked = lit.contains(n)
    let fill: Color = active ? .peach : marked ? color : black ? Color(0x28282F) : Color(0xFAF8F1)
    let foreground: Color = !marked && !active && black ? .ink : Color(0x23232A)
    let compact = range.count > 30
    return VStack(spacing: 4) {
      Spacer(minLength: 0)
      if let shortcut = PianoKey.shortcut(n - shift) {
        Text(shortcut).font(.digits(compact ? 10 : 12, .bold)).foregroundStyle(
          foreground.opacity(0.62))
      }
      if !black && (labels || n == 60) {
        Text(n % 12 == 0 ? PianoKey.name(n) : Guitar.name(n)).lineLimit(1).minimumScaleFactor(0.55)
          .font(.label(compact ? 11 : 14, .bold)).foregroundStyle(foreground)
      }
      if !black { Capsule().fill(n == 60 ? Color.peach : .clear).frame(width: 14, height: 3) }
    }.padding(.bottom, black ? 9 : 8).frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(
        LinearGradient(
          colors: [fill.opacity(black ? 0.9 : 0.83), fill, fill], startPoint: .top,
          endPoint: .bottom), in: RoundedRectangle(cornerRadius: 5)
      )
      .padding(.bottom, active ? 0 : 5)
      .background(black ? Color.black : fill.opacity(0.62), in: RoundedRectangle(cornerRadius: 5))
      .padding(.horizontal, 0.8)
      .accessibilityElement(children: .ignore).accessibilityLabel(PianoKey.name(n))
      .accessibilityAddTraits(.isButton)
      .accessibilityAction {
        key(n, 76)
        key(n, 0)
      }
      .help(
        labels
          ? PianoKey.name(n) + (PianoKey.shortcut(n - shift).map { " · " + $0 } ?? "")
          : "Jouer cette touche")
  }
}

// One staff per clef, natural pitches only in the reading drills.
struct ReadingStaff: View {
  let keys: [Int]
  let cursor: Int
  var body: some View {
    Canvas { ctx, size in
      let step = min(5.2, size.height / 26)
      let center = size.height / 2
      let top = center - 10 * step
      let low = center + 2 * step
      func line(
        _ x: CGFloat, _ y: CGFloat, _ x2: CGFloat, _ y2: CGFloat, _ color: Color,
        _ width: CGFloat = 1
      ) {
        var p = Path()
        p.move(to: CGPoint(x: x, y: y))
        p.addLine(to: CGPoint(x: x2, y: y2))
        ctx.stroke(p, with: .color(color), lineWidth: width)
      }
      for (base, clef) in [(top, "Sol"), (low, "Fa")] {
        for j in 0..<5 {
          let y = base + CGFloat(j) * 2 * step
          line(58, y, size.width - 12, y, .dim.opacity(0.6))
        }
        ctx.draw(
          Text(clef).font(.label(14, .bold)).foregroundStyle(Color.dim),
          at: CGPoint(x: 30, y: base + 4 * step))
        let sign = clef == "Sol" ? "𝄞" : "𝄢"
        ctx.draw(
          Text(sign).font(.system(size: step * 8.4)).foregroundStyle(Color.ink),
          at: CGPoint(x: 78, y: base + (clef == "Sol" ? 4.5 : 3.3) * step))
      }
      for (i, key) in keys.enumerated() {
        let x = 106 + (CGFloat(i) + 0.5) * (size.width - 120) / CGFloat(keys.count)
        let y =
          center - CGFloat((key / 12 - 5) * 7 + [0, 0, 1, 1, 2, 3, 3, 4, 4, 5, 5, 6][key % 12])
          * step
        let color: Color = i == cursor ? .peach : i < cursor ? .mintTone : .ink
        if key == 60 { line(x - 12, y, x + 12, y, color, 1.5) }
        ctx.fill(
          Path(ellipseIn: CGRect(x: x - 7, y: y - 5, width: 14, height: 10)), with: .color(color))
        line(x + 6, y, x + 6, y - 5.3 * step, color, 1.6)
      }
    }.frame(minHeight: 89, idealHeight: 118, maxHeight: 145).surface(12, color: .base)
  }
}
