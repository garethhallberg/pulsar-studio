import SwiftUI

private let names = ["PULSAR-16","VECTOR-9","SQUELCH","NOVA-6","ORBIT-1","MOD 1","MOD 2","MASTER"]
private let colours = [lime,vectorTint,amber,rose,coral,aqua,aqua,cream]

// Limit redraws to the meters. The audio host continues measuring with this window closed.
private struct StereoPeak: View {
    let channel: Int
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1/30)) { _ in
            HStack(spacing: 3) {
                ForEach(0..<2) { side in
                    let peak = Double(mixer_meter(UInt32(2*channel + side)))
                    let h = min(1,max(0,(20*log10(max(peak,0.000001))+60)/63))
                    Rectangle().fill(peak >= 0.99 ? coral : (peak > 0.5 ? amber : lime))
                        .frame(width: 7, height: 100*h)
                        .frame(height: 100, alignment: .bottom).background(ink)
                }
            }
        }
    }
}

private struct Loudness: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.2)) { _ in
            HStack(spacing: 16) {
                ForEach(0..<5) { i in
                    let v = mixer_meter(UInt32(46+i))
                    VStack(spacing: 3) {
                        Text(["M • LUFS","S • LUFS","I • LUFS","TRUE PK","LRA • LU"][i]).font(mono(10)).foregroundStyle(silver)
                        Text(v <= -199 || (i == 4 && mixer_meter(48) <= -199) ? "—" : String(format:"%.1f",v))
                            .font(mono(16)).foregroundStyle(i == 3 && v > -1 ? coral : aqua)
                    }.frame(width: 68)
                }
            }.padding(8).background(ink,in: RoundedRectangle(cornerRadius: 5))
        }
    }
}

private struct Reduction: View {
    let index: Int
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { _ in
            Text(String(format:"GR %.1f dB",mixer_meter(UInt32(index)))).font(mono(11)).foregroundStyle(amber)
        }
    }
}

private struct MixSlider: View {
    let label: String
    let value: Double
    let tint: Color
    var initial = 0.0
    var readout: String? = nil
    let update: (Double) -> Void
    var body: some View {
        VStack(spacing: 3) {
            HStack {
                Text(label).foregroundStyle(silver)
                Spacer()
                Text(readout ?? "\(Int((value*100).rounded()))%").foregroundStyle(tint)
            }.font(mono(10))
            GeometryReader { g in
                let width = max(1,g.size.width-8)
                ZStack(alignment: .leading) {
                    Capsule().fill(ink).frame(height: 5)
                    Capsule().fill(tint.opacity(0.7)).frame(width: width*value+4, height: 5)
                    RoundedRectangle(cornerRadius: 2).fill(cream.gradient).frame(width: 8, height: 13).offset(x: width*value)
                }.frame(height: 16).contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                        let v = (drag.location.x-4)/width
                        if v.isFinite { update(min(1,max(0,v))) }
                    })
            }.frame(height: 16)
        }.onTapGesture(count: 2) { update(initial) }
            .accessibilityElement(children: .combine)
            .accessibilityAdjustableAction { direction in
                update(min(1,max(0,value + (direction == .increment ? 0.01 : -0.01))))
            }
    }
}

struct MixerPanel: View {
    @Environment(Studio.self) private var s
    @State private var selected: Int
    init(selection: Int = 0) { _selected = State(initialValue: selection) }
    @State private var slot = 0
    private var anySolo: Bool { s.mixer.strips.contains { $0.solo } }

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 16) {
                Text("MIXER").font(.system(size: 29,weight: .black).italic())
                key("CLEAR SOLO", active: anySolo, tint: amber) {
                    s.editMix { mix in
                        for i in mix.strips.indices { mix.strips[i].solo = false }
                    }
                }.frame(width: 108).disabled(!anySolo)
                Spacer()
                Loudness()
                Spacer()
                TransportButton(studio: s)
            }
            HStack(spacing: 6) {
                ForEach(0..<8) { i in
                    MixChannel(i: i, selected: selected == i, dim: anySolo && i < 7 && !s.mixer.strips[i].solo) {
                        selected = i
                        slot = 0
                    }
                }
            }
            if selected == 7 {
                HStack(spacing: 6) {
                    ForEach(0..<4) { i in EffectPanel(i: i) }
                }.frame(height: 214)
            } else {
                ChannelEditor(i: selected, slot: $slot).frame(height: 214)
            }
        }.padding(16).frame(width: 1050,height: 680)
            .background(chassis.gradient).foregroundStyle(cream)
    }
}

private struct MixChannel: View {
    @Environment(Studio.self) private var s
    let i: Int
    let selected: Bool
    let dim: Bool
    let select: () -> Void
    private var tint: Color { colours[i] }
    var body: some View {
        VStack(spacing: 9) {
            key(names[i], active: true, tint: dim ? silver : tint, height: 29, action: select)
            if i == 7 {
                VStack(spacing: 8) {
                    ForEach(0..<4) { e in
                        HStack {
                            Lamp(on: s.mixer.fx[e][0] == 1,tint: aqua)
                            Text(Mix.effects[e].name.uppercased()).font(mono(10))
                            Spacer()
                        }
                    }
                }.frame(height: 111)
            } else {
                let x = s.mixer.strips[i]
                let pan = Int(((x.pan-0.5)*200).rounded())
                MixSlider(label: "PAN",value: x.pan,tint: tint,initial: 0.5,
                          readout: pan == 0 ? "C" : "\(pan < 0 ? "L" : "R")\(abs(pan))") { v in
                    s.editMix { $0.strips[i].pan = v }
                }
                MixSlider(label: "ECHO",value: x.echo,tint: tint) { v in s.editMix { $0.strips[i].echo = v } }
                MixSlider(label: "HALL",value: x.hall,tint: tint) { v in s.editMix { $0.strips[i].hall = v } }
            }
            HStack(spacing: 12) {
                SynthFader(label: "LVL",name: names[i]+" level",tint: tint,value: s.mixLevel(i)) { s.setMixLevel(i,$0) }
                StereoPeak(channel: i)
            }
            if i == 7 {
                key("EFFECTS",active: selected,tint: cream,height: 26,action: select)
            } else {
                HStack(spacing: 4) {
                    key("M",active: s.mixMuted(i),tint: coral,height: 26) { s.toggleMixMute(i) }
                        .accessibilityLabel("Mute "+names[i])
                    key("S",active: s.mixer.strips[i].solo,height: 26) { s.editMix { $0.strips[i].solo.toggle() } }
                        .accessibilityLabel("Solo "+names[i])
                }
            }
        }.padding(9).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.black.opacity(0.28),in: RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(selected ? tint : silver.opacity(0.2),lineWidth: selected ? 2 : 1))
    }
}

private struct ChannelEditor: View {
    @Environment(Studio.self) private var s
    let i: Int
    @Binding var slot: Int
    private var x: MixStrip { s.mixer.strips[i] }
    private var id: Int { x.order[slot] }
    private var p: Squeeze { x.slots[id] }
    private var tint: Color { colours[i] }
    private func edit(_ change: (inout Squeeze) -> Void) {
        let index = id
        s.editMix { change(&$0.strips[i].slots[index]) }
    }
    private func move(_ delta: Int) {
        let target = slot + delta
        guard (0..<4).contains(target) else { return }
        s.editMix { $0.strips[i].order.swapAt(slot,target) }
        slot = target
    }

    var body: some View {
        HStack(spacing: 24) {
            VStack(spacing: 12) {
                Text(names[i]+"   /   EQ").foregroundStyle(tint)
                ForEach(0..<3) { j in
                    let value = x.eq[2-j]
                    MixSlider(label: ["HIGH","MID","LOW"][j],value: value,tint: tint,initial: 0.5,
                              readout: String(format:"%+.1f dB",(value-0.5)*24)) { v in
                        s.editMix { $0.strips[i].eq[2-j] = v }
                    }
                }
            }.frame(width: 162)
            VStack(spacing: 9) {
                Menu("KEY  •  "+(MixStrip.keys.first { $0.0 == x.key }?.1 ?? "Kicks")) {
                    ForEach(MixStrip.keys,id: \.0) { pair in
                        Button(pair.1) { s.editMix { $0.strips[i].key = pair.0 } }
                    }
                }
                MixSlider(label: "DUCK",value: x.duck,tint: tint,readout: x.duck < 0.01 ? "OFF" : String(format:"−%.1f dB",x.duck*24)) { v in
                    s.editMix { $0.strips[i].duck = v }
                }
                MixSlider(label: "TIME",value: x.duckTime,tint: tint,initial: 0.35,
                          readout: "\(Int((40+x.duckTime*560).rounded())) ms") { v in s.editMix { $0.strips[i].duckTime = v } }
                MixSlider(label: "DRIVE",value: x.drive,tint: tint) { v in s.editMix { $0.strips[i].drive = v } }
            }.frame(width: 180)
            Divider()
            VStack(spacing: 15) {
                HStack {
                    Text("INSERTS").foregroundStyle(tint)
                    ForEach(0..<4) { j in
                        let item = x.slots[x.order[j]]
                        key("\(j+1)  " + (item.present ? (item.on ? "SQZ" : "OFF") : "—"),
                            active: j == slot,tint: tint,height: 26) { slot = j }
                    }
                    key("◀",height: 26) { move(-1) }.frame(width: 34).disabled(slot == 0)
                    key("▶",height: 26) { move(1) }.frame(width: 34).disabled(slot == 3)
                }
                if p.present {
                    HStack {
                        key("SQUEEZE",active: p.on,tint: aqua,height: 28) { edit { $0.on.toggle() } }
                        Reduction(index: 18+i*4+id)
                        Menu("Attack  "+Mix.attacks[Int(p.attack)]) {
                            ForEach(0..<6) { j in Button(Mix.attacks[j]) { edit { $0.attack = Double(j) } } }
                        }.frame(width: 160)
                        key("REMOVE",height: 28) { edit { $0 = Squeeze() } }
                    }
                    HStack(spacing: 14) {
                        MixSlider(label: "SUSTAIN",value: p.sustain,tint: aqua,initial: 0.4) { v in edit { $0.sustain = v } }
                        MixSlider(label: "RELEASE",value: p.release,tint: aqua,initial: 0.4) { v in edit { $0.release = v } }
                        MixSlider(label: "MIX",value: p.mix,tint: aqua,initial: 1) { v in edit { $0.mix = v } }
                        MixSlider(label: "LEVEL",value: p.level,tint: aqua,initial: 0.5) { v in edit { $0.level = v } }
                    }
                } else {
                    key("+  SQUEEZE") { edit { $0.present = true; $0.on = true } }.frame(width: 160)
                    Text("Add a 4:1 compressor to slot \(slot+1).").foregroundStyle(silver)
                }
            }
        }.font(mono(12)).padding(18).frame(maxWidth: .infinity,maxHeight: .infinity)
            .background(.black.opacity(0.3),in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct EffectPanel: View {
    @Environment(Studio.self) private var s
    let i: Int
    private var effect: Mix.Effect { Mix.effects[i] }
    private var tint: Color { [amber,vectorTint,aqua,coral][i] }
    private func set(_ j: Int, _ v: Double) { s.editMix { $0.fx[i][j] = v } }
    var body: some View {
        VStack(spacing: 10) {
            HStack {
                key(effect.name.uppercased(),active: s.mixer.fx[i][0] == 1,tint: tint,height: 26) {
                    set(0,1-s.mixer.fx[i][0])
                }
                if i >= 2 { Reduction(index: 14+i) }
            }
            HStack(spacing: 12) {
                VStack(spacing: 7) {
                    ForEach(1..<effect.settings.count,id: \.self) { j in
                        let (name,d,kind) = effect.settings[j]
                        let v = s.mixer.fx[i][j]
                        switch kind {
                        case .amount:
                            MixSlider(label: name == "ret" ? "RETURN" : name.uppercased(),value: v,
                                      tint: tint,initial: d) { set(j,$0) }
                        case .ceiling:
                            MixSlider(label: "CEILING",value: (v+12)/12,tint: tint,initial: 11/12,
                                      readout: String(format:"%.1f dBTP",v)) { set(j,12*$0-12) }
                        default: EmptyView()
                        }
                    }
                }
                if i == 0 || i == 2 {
                    VStack(spacing: 6) {
                        ForEach(1..<effect.settings.count,id: \.self) { j in
                            let (name,_,kind) = effect.settings[j]
                            let v = s.mixer.fx[i][j]
                            switch kind {
                            case .steps(let options):
                                Text(name.uppercased()).font(mono(10)).foregroundStyle(silver)
                                Menu(options[Int(v)]) {
                                    ForEach(options.indices,id: \.self) { n in Button(options[n]) { set(j,Double(n)) } }
                                }
                            case .toggle:
                                key(name.uppercased(),active: v == 1,tint: tint,height: 22) { set(j,1-v) }
                            default: EmptyView()
                            }
                        }
                    }.frame(width: 90)
                }
            }
            Spacer(minLength: 0)
        }.padding(10).frame(maxWidth: .infinity,maxHeight: .infinity)
            .background(.black.opacity(0.28),in: RoundedRectangle(cornerRadius: 7))
    }
}
