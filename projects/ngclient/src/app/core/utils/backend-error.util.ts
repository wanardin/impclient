export function localizeBackendError(message: string): string {
  const trimmed = message.trim();

  if (/^The value cannot be an empty string\.\s*\(Parameter 'path'\)$/i.test(trimmed)) {
    return $localize`:@@errEmptyPath:The value cannot be an empty string. (Parameter 'path')`;
  }

  const emptyParamMatch = /^The value cannot be an empty string\.\s*\(Parameter '([^']+)'\)$/i.exec(trimmed);
  if (emptyParamMatch) {
    const param = emptyParamMatch[1];
    return $localize`:@@errEmptyParameter:The value cannot be an empty string. (Parameter '${param}:param:')`;
  }

  return message;
}
