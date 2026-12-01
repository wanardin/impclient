# Regras do Projeto — `impclient` (Fork do Duplicati `ngclient`)

Este repositório é um fork do cliente web oficial do Duplicati (`duplicati/ngclient`), mantido na branch `brand/main` para personalização visual (rebranding / white-label).

## Stack e Ferramentas

- **Runtime / Gerenciador de Pacotes:** `bun` (`bun@1.4.4`). **Sempre** use `bun` em vez de `npm` ou `yarn`.
  - Instalar dependências: `bun install --frozen-lockfile`
  - Servidor de desenvolvimento: `bun run start` (Angular dev server + `watch:font` em `http://localhost:4200`)
  - Build de desenvolvimento: `bun run build:dev`
  - Build de produção: `bun run build:prod`
  - Testes unitários (CI): `bun run test:ci`
  - Testes E2E: `bun run test:e2e`
  - Verificação de locales: `bun run check:locales` e `bun run test:locales`
- **Framework:** Angular (`22.2.x`, modo *zoneless*) + TypeScript (`~6.0.3`).
- **UI / Estilos:** `@ship-ui/core` (`^0.23.5`, com patch em `patches/@ship-ui%2Fcore@0.23.5.patch`) e SCSS (`projects/ngclient/src/styles.scss`). **Não** introduza Tailwind CSS nem outras bibliotecas de UI sem solicitação explícita.
- **Formatação:** Prettier (`.prettierrc` e `.editorconfig`).

## Diretrizes de Rebranding e Arquitetura

1. **Preserve contratos de backend e lógica de negócio:**
   - Não altere assinaturas de serviços de API, endpoints `/api`, WebSockets (`/notifications`) nem arquivos gerados pelo OpenAPI (`bun run gen:openapi`).
   - O proxy de desenvolvimento local fica em `projects/ngclient/src/proxy-localhost.conf.mjs`.
2. **Isole alterações visuais:**
   - Concentre a identidade visual em `projects/ngclient/src/styles.scss`, variáveis CSS/tokens do ShipUI, `projects/ngclient/src/index.html`, `projects/ngclient/src/assets/` e textos/traduções em `projects/ngclient/src/locale/`.
   - Evite refatorar componentes ou lógica fora do escopo visual para reduzir conflitos em futuros merges com `upstream` (`duplicati/ngclient`).
3. **Verificação após alterações:**
   - Após mudanças de estilo ou layout, valide com `bun run build:dev` (ou `bun run test:ci`) e, quando o servidor estiver rodando em `http://localhost:4200`, inspecione visualmente via Chrome DevTools.
