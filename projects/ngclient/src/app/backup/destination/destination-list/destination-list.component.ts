import { KeyboardActionDirective } from '../../../core/directives/keyboard-action.directive';
import { ChangeDetectionStrategy, Component, computed, inject, input, output, signal } from '@angular/core';
import { form, FormField } from '@angular/forms/signals';
import { ShipButton } from '@ship-ui/core/ship-button';
import { ShipFormField } from '@ship-ui/core/ship-form-field';
import { ShipIcon } from '@ship-ui/core/ship-icon';
import { RemoteDestinationType } from '../../../core/openapi';
import { DestinationConfigState } from '../../../core/states/destinationconfig.state';
import { SysinfoState } from '../../../core/states/sysinfo.state';
import { DestinationListItemComponent } from '../destination-list-item/destination-list-item.component';

const HIDDEN_DESTINATION_KEYS = new Set<string>([
  's3-sakuracloud',
  's3-wasabi',
  's3-linode',
  's3-blomp',
  'box',
  'storjapikey',
  's3-dincloud',
  's3-dosya',
  's3-dunkel',
  's3-exoscale',
  'tahoe',
  's3-digitalocean',
  'drimecloud',
  'b2',
  'filen',
  's3-hetzner',
  's3-hosteurope',
  's3-huawei',
  's3-synologyc2',
  's3-storadera',
  's3-selectel',
  's3-seagatelyve',
  's3-scaleway',
  's3-rabata',
  's3-polisystems',
  'pcloud',
  's3-ovhcloud',
  's3-neon',
  'storjaccessgrant',
  'jottacloud',
  's3-ionos',
  's3-internxt',
  's3-infomaniak',
  's3-ibmcos',
  'e2',
  's3-impossiblecloud',
  'duplicati',
]);

@Component({
  selector: 'app-destination-list',
  imports: [
    KeyboardActionDirective,
    DestinationListItemComponent,
    FormField,
    ShipFormField,
    ShipButton,
    ShipIcon,
  ],
  templateUrl: './destination-list.component.html',
  styleUrl: './destination-list.component.scss',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class DestinationListComponent {
  #destinationState = inject(DestinationConfigState);
  #sysinfo = inject(SysinfoState);

  showAsSources = input<boolean>(false);
  moduleType = input<RemoteDestinationType>('Backend');
  hideIcon = input<boolean>(false);
  setDestination = output<string>();

  inputForm = form(signal({ destinationSearchTerm: '', showAllDestinations: false }));
  destinationSearchTerm = this.inputForm.destinationSearchTerm().value;
  showAllDestinations = this.inputForm.showAllDestinations().value;

  destinationTypeOptions = computed(() => {
    const type = this.moduleType();
    switch (type) {
      case 'SourceProvider':
        return this.#destinationState.sourceProviderOptions();
      case 'RestoreDestinationProvider':
        return this.#destinationState.restoreDestinationOptions();
      case 'Backend':
      default:
        return this.#destinationState.backendDestinationOptions();
    }
  });

  destinationTypeOptionsFocused = computed(() => {
    const knownBackends = this.#sysinfo.backendModules();
    // Patch sortOrder based on deprecation and untested flags
    const options = this.destinationTypeOptions()
      .filter((item) => !HIDDEN_DESTINATION_KEYS.has((item.customKey ?? item.key).toLowerCase()))
      .map((item) => {
      const b = knownBackends.find((x) => x.Key == item.key);

      if (b) item = { ...item, sortOrder: b.IsDeprecated ? -1 : b.IsUntested ? -3 : item.sortOrder };
      return item;
    });

    const searchTerm = this.destinationSearchTerm().toLowerCase();
    const showAll = this.showAllDestinations();

    const sortedOptions = [...options]
      .sort((a, b) => {
        const sortOrderA = a.sortOrder ?? 0;
        const sortOrderB = b.sortOrder ?? 0;

        if (sortOrderA !== sortOrderB) {
          return sortOrderB - sortOrderA;
        }

        return a.displayName.localeCompare(b.displayName);
      })
      // Remove hidden options
      .filter((option) => {
        if (showAll) return true;

        const sortOrder = option.sortOrder ?? 0;
        // Show on direct match even if hidden
        if (sortOrder < 0 && searchTerm?.length) {
          if (option.key.toLocaleLowerCase() === searchTerm.toLocaleLowerCase()) return true;
          if (option.customKey?.toLocaleLowerCase() === searchTerm.toLocaleLowerCase()) return true;
        }
        return sortOrder >= 0;
      });

    // const sortedOptions = options.filter((option) => (option.sortOrder ?? 0) >= 0);

    if (searchTerm) {
      return sortedOptions.filter((option) => option.searchTerms.toLowerCase().includes(searchTerm));
    }

    return sortedOptions;
  });
}
