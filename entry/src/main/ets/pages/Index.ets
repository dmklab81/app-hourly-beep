import common from '@ohos.app.ability.common'
import { AppSettings, loadSettings, saveSettings } from '../common/Settings'
import { doBip } from '../service/BipService'

const CROWN_THRESHOLD: number = 20  // px acumulados por passo de 10min

@Entry
@Component
struct IndexPage {
  @State settings: AppSettings = new AppSettings()
  // Picker drafts. The main screen and beep timer use the committed settings.
  @State bedStartHour: number = 22
  @State bedStartMin: number = 0
  @State bedEndHour: number = 7
  @State bedEndMin: number = 0
  @State showStartPicker: boolean = false
  @State showEndPicker: boolean = false

  private intervalId: number = -1
  private context = getContext(this) as common.UIAbilityContext
  private scroller: Scroller = new Scroller()
  private startCrownScroller: Scroller = new Scroller()
  private endCrownScroller: Scroller = new Scroller()
  private startAccum: number = 0
  private endAccum: number = 0

  async aboutToAppear(): Promise<void> {
    this.settings = await loadSettings(this.context)
    this.startTimer()
  }

  private openBedtimePicker(isStart: boolean): void {
    const savedTime = isStart ? this.settings.bedtimeStart : this.settings.bedtimeEnd
    const parts = savedTime.split(':')
    const hour = Number(parts[0])
    const minute = Math.round(Number(parts[1]) / 10) * 10 % 60
    if (isStart) {
      this.bedStartHour = hour
      this.bedStartMin = minute
      this.showStartPicker = true
    } else {
      this.bedEndHour = hour
      this.bedEndMin = minute
      this.showEndPicker = true
    }
  }

  private async confirmBedtimePicker(isStart: boolean): Promise<void> {
    if (isStart ? !this.showStartPicker : !this.showEndPicker) return
    const hour = isStart ? this.bedStartHour : this.bedEndHour
    const minute = isStart ? this.bedStartMin : this.bedEndMin
    const value = `${this.pad(hour)}:${this.pad(minute)}`
    if (isStart) {
      this.showStartPicker = false
    } else {
      this.showEndPicker = false
    }
    await this.persist(this.copyWith(isStart ? 'bedtimeStart' : 'bedtimeEnd', value))
  }

  onBackPress(): boolean {
    if (this.showStartPicker) { this.showStartPicker = false; return true }
    if (this.showEndPicker)   { this.showEndPicker   = false; return true }
    return false
  }

  aboutToDisappear(): void {
    if (this.intervalId !== -1) { clearInterval(this.intervalId); this.intervalId = -1 }
  }

  private startTimer(): void {
    if (this.intervalId !== -1) clearInterval(this.intervalId)
    this.intervalId = setInterval(async () => {
      const now = new Date()
      const m = now.getMinutes(), s = now.getSeconds()
      if ((m === 0 || m === 30) && s < 5) await doBip(this.settings)
    }, 5000)
  }

  private copyWith(field: string, value: boolean | number | string): AppSettings {
    const s = new AppSettings()
    s.enabled        = field === 'enabled'        ? value as boolean : this.settings.enabled
    s.volume         = field === 'volume'         ? value as number  : this.settings.volume
    s.bedtimeEnabled = field === 'bedtimeEnabled' ? value as boolean : this.settings.bedtimeEnabled
    s.bedtimeStart   = field === 'bedtimeStart'   ? value as string  : this.settings.bedtimeStart
    s.bedtimeEnd     = field === 'bedtimeEnd'     ? value as string  : this.settings.bedtimeEnd
    s.freq           = field === 'freq'           ? value as number  : this.settings.freq
    s.fullHourPulses = field === 'fullHourPulses' ? value as number  : this.settings.fullHourPulses
    s.halfHourPulses = field === 'halfHourPulses' ? value as number  : this.settings.halfHourPulses
    return s
  }

  private async persist(s: AppSettings): Promise<void> {
    this.settings = s
    await saveSettings(this.context, s)
  }

  private pad(n: number): string { return n < 10 ? `0${n}` : `${n}` }

  private incMin(isStart: boolean): void {
    const cur = isStart ? this.bedStartMin : this.bedEndMin
    const next = (cur + 10) % 60
    if (isStart) {
      if (next === 0) this.bedStartHour = (this.bedStartHour + 1) % 24
      this.bedStartMin = next
    } else {
      if (next === 0) this.bedEndHour = (this.bedEndHour + 1) % 24
      this.bedEndMin = next
    }
  }

  private decMin(isStart: boolean): void {
    const cur = isStart ? this.bedStartMin : this.bedEndMin
    const prev = (cur - 10 + 60) % 60
    if (isStart) {
      if (prev === 50) this.bedStartHour = (this.bedStartHour + 23) % 24
      this.bedStartMin = prev
    } else {
      if (prev === 50) this.bedEndHour = (this.bedEndHour + 23) % 24
      this.bedEndMin = prev
    }
  }

  build() {
    Stack() {

      // ── Tela principal ──
      Scroll(this.scroller) {
        Column({ space: 12 }) {

          Text('Hourly Beep')
            .fontSize(18).fontWeight(FontWeight.Bold)
            .fontColor('#FFFFFF').margin({ top: 16, bottom: 4 })

          Row() {
            Text('Active').fontSize(15).fontColor('#CCCCCC').flexGrow(1)
            Toggle({ type: ToggleType.Switch, isOn: this.settings.enabled })
              .selectedColor('#ff61e24a')
              .onChange(async (val) => { await this.persist(this.copyWith('enabled', val)) })
          }
          .width('88%').padding({ left: 12, right: 26, top: 10, bottom: 10 })
          .backgroundColor('#1E1E2E').borderRadius(12)

          Column({ space: 6 }) {
            Text(`Volume: ${this.settings.volume}%`).fontSize(13).fontColor('#CCCCCC')
            Slider({ value: this.settings.volume, min: 0, max: 100, step: 10, style: SliderStyle.OutSet })
              .selectedColor('#4A90E2')
              .onChange(async (val) => { await this.persist(this.copyWith('volume', Math.round(val))) })
          }
          .width('88%').padding({ left: 14, right: 14, top: 10, bottom: 10 })
          .backgroundColor('#1E1E2E').borderRadius(12)

          Column({ space: 6 }) {
            Text(`Freq: ${this.settings.freq} Hz`).fontSize(13).fontColor('#CCCCCC')
            Slider({ value: this.settings.freq, min: 500, max: 8000, step: 500, style: SliderStyle.OutSet })
              .selectedColor('#4A90E2')
              .onChange(async (val) => { await this.persist(this.copyWith('freq', Math.round(val))) })
          }
          .width('88%').padding({ left: 14, right: 14, top: 10, bottom: 10 })
          .backgroundColor('#1E1E2E').borderRadius(12)

          Column({ space: 6 }) {
            Text(`Full Hour: ${this.settings.fullHourPulses} bips`).fontSize(13).fontColor('#CCCCCC')
            Slider({ value: this.settings.fullHourPulses, min: 1, max: 6, step: 1, style: SliderStyle.OutSet })
              .selectedColor('#4A90E2')
              .onChange(async (val) => { await this.persist(this.copyWith('fullHourPulses', Math.round(val))) })
          }
          .width('88%').padding({ left: 14, right: 14, top: 10, bottom: 10 })
          .backgroundColor('#1E1E2E').borderRadius(12)

          Column({ space: 6 }) {
            Text(`Half Hour: ${this.settings.halfHourPulses} bips`).fontSize(13).fontColor('#CCCCCC')
            Slider({ value: this.settings.halfHourPulses, min: 0, max: 4, step: 1, style: SliderStyle.OutSet })
              .selectedColor('#4A90E2')
              .onChange(async (val) => { await this.persist(this.copyWith('halfHourPulses', Math.round(val))) })
          }
          .width('88%').padding({ left: 14, right: 14, top: 10, bottom: 10 })
          .backgroundColor('#1E1E2E').borderRadius(12)

          Button('Beep Test')
            .width('88%').height(40).fontSize(14)
            .backgroundColor('#2A6496').borderRadius(12)
            .onClick(async () => { await doBip(this.settings, true) })

          Column({ space: 10 }) {
            Row() {
              Text('Bed time').fontSize(14).fontColor('#CCCCCC').flexGrow(1)
              Toggle({ type: ToggleType.Switch, isOn: this.settings.bedtimeEnabled })
                .selectedColor('#4A90E2')
                .onChange(async (val) => { await this.persist(this.copyWith('bedtimeEnabled', val)) })
            }
            if (this.settings.bedtimeEnabled) {
              Row({ space: 10 }) {
                Column({ space: 4 }) {
                  Text('Start').fontSize(11).fontColor('#888888')
                  Button(this.settings.bedtimeStart)
                    .fontSize(13).fontColor(Color.White).backgroundColor('#3A3A5C')
                    .borderRadius(8).width(68).height(36)
                    .onClick(() => { this.openBedtimePicker(true) })
                }
                Text('→').fontSize(16).fontColor('#888888')
                Column({ space: 4 }) {
                  Text('End').fontSize(11).fontColor('#888888')
                  Button(this.settings.bedtimeEnd)
                    .fontSize(13).fontColor(Color.White).backgroundColor('#3A3A5C')
                    .borderRadius(8).width(68).height(36)
                    .onClick(() => { this.openBedtimePicker(false) })
                }
              }.justifyContent(FlexAlign.Center)
            }
          }
          .width('88%').padding({ left: 14, right: 14, top: 10, bottom: 14 })
          .backgroundColor('#1E1E2E').borderRadius(12)

        }
        .width('100%').alignItems(HorizontalAlign.Center).padding({ bottom: 24 })
      }
      .id('mainScroll')
      .width('100%').height('100%')
      .focusable(true).defaultFocus(true)
      .digitalCrownSensitivity(CrownSensitivity.MEDIUM)
      .onAppear(() => { focusControl.requestFocus('mainScroll') })

      // ── Picker Start ──
      if (this.showStartPicker) {
        Column({ space: 0 }) {
          Text('Start').fontSize(14).fontColor('#CCCCCC').margin({ top: 14 })

          Row({ space: 10 }) {
            // Hora
            Column({ space: 4 }) {
              Button('+')
                .width(50).height(28).fontSize(16).fontColor('#CCCCCC')
                .backgroundColor('#2A2A3C').borderRadius(8)
                .onClick(() => { this.bedStartHour = (this.bedStartHour + 1) % 24 })
              Text(this.pad(this.bedStartHour))
                .fontSize(34).fontColor('#FFFFFF').fontWeight(FontWeight.Bold)
                .width(58).textAlign(TextAlign.Center)
              Button('-')
                .width(50).height(28).fontSize(16).fontColor('#CCCCCC')
                .backgroundColor('#2A2A3C').borderRadius(8)
                .onClick(() => { this.bedStartHour = (this.bedStartHour + 23) % 24 })
            }

            Text(':').fontSize(34).fontColor('#666688').margin({ bottom: 4 })

            // Minuto — coroa via onScrollFrameBegin
            Column({ space: 4 }) {
              Button('+')
                .width(50).height(28).fontSize(16).fontColor('#4A90E2')
                .backgroundColor('#2A2A3C').borderRadius(8)
                .onClick(() => { this.incMin(true) })

              // Scroll captura a coroa; offsetRemain:0 impede movimento real
              Scroll(this.startCrownScroller) {
                Column() {
                  Text('').height(150)
                  Text(this.pad(this.bedStartMin))
                    .fontSize(34).fontWeight(FontWeight.Bold).fontColor('#4A90E2')
                    .width(58).textAlign(TextAlign.Center)
                  Text('').height(150)
                }
              }
              .width(58).height(44)
              .scrollBar(BarState.Off)
              .focusable(true).defaultFocus(true)
              .digitalCrownSensitivity(CrownSensitivity.MEDIUM)
              .onAppear(() => {
                this.startAccum = 0
                this.startCrownScroller.scrollTo({ xOffset: 0, yOffset: 150 })
              })
              .onScrollFrameBegin((offset: number) => {
                this.startAccum += offset
                if (this.startAccum >= CROWN_THRESHOLD) {
                  this.startAccum -= CROWN_THRESHOLD
                  this.incMin(true)
                } else if (this.startAccum <= -CROWN_THRESHOLD) {
                  this.startAccum += CROWN_THRESHOLD
                  this.decMin(true)
                }
                return { offsetRemain: 0 }
              })

              Button('-')
                .width(50).height(28).fontSize(16).fontColor('#4A90E2')
                .backgroundColor('#2A2A3C').borderRadius(8)
                .onClick(() => { this.decMin(true) })
            }
          }

          Row({ space: 10 }) {
            Button('Cancel').width('42%').height(34).fontSize(13)
              .backgroundColor('#3A3A5C').borderRadius(10)
              .onClick(() => { this.showStartPicker = false })
            Button('OK').width('42%').height(34).fontSize(13)
              .backgroundColor('#4A90E2').borderRadius(10)
              .onClick(async () => { await this.confirmBedtimePicker(true) })
          }.margin({ bottom: 14 })
        }
        .width('100%').height('100%').backgroundColor('#0F0F1A')
        .justifyContent(FlexAlign.SpaceBetween).alignItems(HorizontalAlign.Center)
      }

      // ── Picker End ──
      if (this.showEndPicker) {
        Column({ space: 0 }) {
          Text('End').fontSize(14).fontColor('#CCCCCC').margin({ top: 14 })

          Row({ space: 10 }) {
            // Hora
            Column({ space: 4 }) {
              Button('+')
                .width(50).height(28).fontSize(16).fontColor('#CCCCCC')
                .backgroundColor('#2A2A3C').borderRadius(8)
                .onClick(() => { this.bedEndHour = (this.bedEndHour + 1) % 24 })
              Text(this.pad(this.bedEndHour))
                .fontSize(34).fontColor('#FFFFFF').fontWeight(FontWeight.Bold)
                .width(58).textAlign(TextAlign.Center)
              Button('-')
                .width(50).height(28).fontSize(16).fontColor('#CCCCCC')
                .backgroundColor('#2A2A3C').borderRadius(8)
                .onClick(() => { this.bedEndHour = (this.bedEndHour + 23) % 24 })
            }

            Text(':').fontSize(34).fontColor('#666688').margin({ bottom: 4 })

            // Minuto — coroa via onScrollFrameBegin
            Column({ space: 4 }) {
              Button('+')
                .width(50).height(28).fontSize(16).fontColor('#4A90E2')
                .backgroundColor('#2A2A3C').borderRadius(8)
                .onClick(() => { this.incMin(false) })

              Scroll(this.endCrownScroller) {
                Column() {
                  Text('').height(150)
                  Text(this.pad(this.bedEndMin))
                    .fontSize(34).fontWeight(FontWeight.Bold).fontColor('#4A90E2')
                    .width(58).textAlign(TextAlign.Center)
                  Text('').height(150)
                }
              }
              .width(58).height(44)
              .scrollBar(BarState.Off)
              .focusable(true).defaultFocus(true)
              .digitalCrownSensitivity(CrownSensitivity.MEDIUM)
              .onAppear(() => {
                this.endAccum = 0
                this.endCrownScroller.scrollTo({ xOffset: 0, yOffset: 150 })
              })
              .onScrollFrameBegin((offset: number) => {
                this.endAccum += offset
                if (this.endAccum >= CROWN_THRESHOLD) {
                  this.endAccum -= CROWN_THRESHOLD
                  this.incMin(false)
                } else if (this.endAccum <= -CROWN_THRESHOLD) {
                  this.endAccum += CROWN_THRESHOLD
                  this.decMin(false)
                }
                return { offsetRemain: 0 }
              })

              Button('-')
                .width(50).height(28).fontSize(16).fontColor('#4A90E2')
                .backgroundColor('#2A2A3C').borderRadius(8)
                .onClick(() => { this.decMin(false) })
            }
          }

          Row({ space: 10 }) {
            Button('Cancel').width('42%').height(34).fontSize(13)
              .backgroundColor('#3A3A5C').borderRadius(10)
              .onClick(() => { this.showEndPicker = false })
            Button('OK').width('42%').height(34).fontSize(13)
              .backgroundColor('#4A90E2').borderRadius(10)
              .onClick(async () => { await this.confirmBedtimePicker(false) })
          }.margin({ bottom: 14 })
        }
        .width('100%').height('100%').backgroundColor('#0F0F1A')
        .justifyContent(FlexAlign.SpaceBetween).alignItems(HorizontalAlign.Center)
      }

    }
    .width('100%').height('100%').backgroundColor('#0F0F1A')
  }
}
