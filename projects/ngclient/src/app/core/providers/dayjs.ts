import { InjectionToken, Provider } from '@angular/core';
import dayjs from 'dayjs/esm';
import duration from 'dayjs/esm/plugin/duration';
import relativeTime from 'dayjs/esm/plugin/relativeTime';
import { DAYJS_LOCALES } from '../locales/dayjs.const';
import { DEFAULT_LOCALE } from '../locales/locale-definitions';

export const DAYJS = new InjectionToken<typeof dayjs>('Dayjs');

export const DayJsProvider: Provider = {
  provide: DAYJS,
  useFactory: () => {
    const locale = (localStorage.getItem('v1:duplicati:locale') ?? DEFAULT_LOCALE).toLowerCase().trim();

    const simpleLocale = DAYJS_LOCALES[locale] ?? DAYJS_LOCALES[locale.split('-')[0]] ?? DAYJS_LOCALES['en-us'];

    dayjs.extend(relativeTime);
    dayjs.extend(duration);
    dayjs.locale(simpleLocale);

    return dayjs;
  },
};
