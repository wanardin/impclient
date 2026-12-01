import { NgTemplateOutlet } from '@angular/common';
import { ChangeDetectionStrategy, Component, computed, inject, signal } from '@angular/core';
import { defer } from 'rxjs';
import { ShipButton } from '@ship-ui/core/ship-button';
import { ShipDialogService } from '@ship-ui/core/ship-dialog';
import { ShipIcon } from '@ship-ui/core/ship-icon';
import { ShipMenu } from '@ship-ui/core/ship-menu';
import { ShipTooltip } from '@ship-ui/core/ship-tooltip';
import { LayoutState, THEME_OPTIONS, ThemeMode } from '../../../layout/layout.state';
import { DuplicatiServer } from '../../openapi';
import { ServerStateService } from '../../services/server-state.service';
import { RelayconfigState } from '../../states/relayconfig.state';
import { SysinfoState } from '../../states/sysinfo.state';
import { BackupProgressComponent } from '../backup-progress/backup-progress.component';
import { MobileMenuToggleComponent } from '../mobile-menu-toggle/mobile-menu-toggle.component';
import ServiceHubComponent from '../service-hub/service-hub.component';
import { PauseDialogComponent } from './pause-dialog/pause-dialog.component';
import { StatusBarState } from './status-bar.state';
import ThrottleSettingsDialogComponent from './throttle-settings-dialog/throttle-settings-dialog.component';

@Component({
  selector: 'app-status-bar',
  imports: [
    NgTemplateOutlet,
    ServiceHubComponent,
    ShipIcon,
    ShipButton,
    ShipMenu,
    ShipTooltip,
    MobileMenuToggleComponent,
    BackupProgressComponent,
  ],
  templateUrl: './status-bar.component.html',
  styleUrl: './status-bar.component.scss',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export default class StatusBarComponent {
  readonly throttleLabel = $localize`Throttle network speed`;
  #dupServer = inject(DuplicatiServer);
  #statusBarState = inject(StatusBarState);
  #dialog = inject(ShipDialogService);
  #serverState = inject(ServerStateService);
  #relayconfigState = inject(RelayconfigState);
  #sysinfo = inject(SysinfoState);
  #layoutState = inject(LayoutState);

  themeMode = this.#layoutState.themeMode;
  themeOptions = THEME_OPTIONS;
  currentTheme = computed(() => THEME_OPTIONS.find((option) => option.value === this.themeMode()) ?? THEME_OPTIONS[0]);
  themeMenuLabel = computed(() => $localize`Theme: ${this.currentTheme().label}`);

  clientIsRunning = this.#statusBarState.clientIsRunning;
  isResuming = this.#statusBarState.isResuming;
  runningTask = computed(() => this.#serverState.serverState()?.ActiveTask?.Item1);
  isStopping = computed(() => this.runningTask() == this.#taskStopRequested());
  #taskStopRequested = signal(-1);

  openThrottleSettingsDialog() {
    this.#dialog.open(ThrottleSettingsDialogComponent, {
      maxWidth: '550px',
      width: '100%',
    });
  }

  setThemeMode(mode: ThemeMode) {
    this.#layoutState.setThemeMode(mode);
  }

  openPauseDialog() {
    this.#dialog.open(PauseDialogComponent, {
      maxWidth: '550px',
      width: '100%',
    });
  }

  pauseResume() {
    if (this.clientIsRunning()) {
      this.openPauseDialog();
      return;
    }

    this.#statusBarState.pauseResume().subscribe();
  }

  stop() {
    const taskId = this.runningTask();
    if (!taskId) return;
    this.#taskStopRequested.set(taskId);
    defer(() => this.#dupServer.postApiV1TaskByTaskidStop({ path: { taskid: taskId } })).subscribe();
  }

  abort() {
    const taskId = this.runningTask();
    if (!taskId) return;
    defer(() => this.#dupServer.postApiV1TaskByTaskidAbort({ path: { taskid: taskId } })).subscribe();
  }

  ngAfterViewInit() {
    const defaultConnectionMethod =
      this.#relayconfigState.relayIsEnabled() || !this.#sysinfo.hasWebSocket() ? 'longpoll' : 'websocket';
    this.#statusBarState.setConnectionMethod(defaultConnectionMethod);
  }
}
