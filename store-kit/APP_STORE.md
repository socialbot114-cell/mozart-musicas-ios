# Kit de Submissão — App Store Connect

App: **Músicas para Estudar**

Use este arquivo para preencher o App Store Connect. Os screenshots prontos estão em `store-kit/screenshots/`.

## Informações do App

- Nome: `Músicas para Estudar`
- Subtítulo: `Música clássica para foco e estudo`
- Categoria principal: `Music`
- Categoria secundária: `Education`
- Preço: `Gratuito`
- Bundle ID: `br.com.musicaspara.estudar`
- Apple ID: `6813681353`
- SKU: `mozart-musicas` (identificador interno do app; não é o Product ID do IAP)
- Copyright: `2026 <CONFERIR titular>` *(preencha com o titular dos direitos)*

## Texto promocional

50 gravações clássicas licenciadas, offline e organizadas para ajudar você a focar, ler e descansar.

## Descrição

Músicas para Estudar é uma curadoria offline de música clássica e brasileira para concentração, leitura e descanso.

Cada gravação publicada tem fonte, licença e território verificados. A experiência musical funciona sem internet, sem conta e sem anúncios.

Recursos:

- 50 gravações de domínio público com origem verificada.
- Seis coleções: Foco profundo, Piano para dormir, Piano para estudar, Clássica para leitura, Barroco e Música brasileira.
- Player imersivo com progresso e controles de reprodução.
- Mini-player persistente para retomar a qualquer momento.
- Contribuição avulsa e opcional de R$ 10 para apoiar o desenvolvimento, processada pela App Store.
- Timer de foco de 25, 50 e 90 minutos.
- Capas editoriais e biblioteca pesquisável.
- Layout próprio para iPad com barra lateral.

Não é necessário criar uma conta. O conteúdo musical funciona offline. O app não exibe anúncios nem coleta dados pessoais; uma conexão é necessária para compras opcionais processadas pela App Store.

## Palavras-chave

musica,classico,foco,estudo,concentracao,piano,leitura,relaxar,bach,mozart

## Compra no app

- Product ID: `musicapara.estudar.donation.r10` (copiado exatamente do App Store Connect; é diferente do Bundle ID)
- Tipo: `Non-Consumable` / Não consumível (uma contribuição por Apple ID; oferecer restauração)
- Nome: `Contribuição de R$ 10`
- Preço de referência: `R$ 10,00` no Brasil
- Localização: português do Brasil (`pt_BR`)
- Descrição: `Contribuição avulsa para apoiar o desenvolvimento do app.`
- Status informado: `Pronto para revisão`; vincular este IAP à versão 1.1 e submetê-lo junto do novo build.

## Novidades desta versão

- Nova identidade editorial com home, coleções e capas por categoria.
- Player imersivo e mini-player persistente.
- Contribuição avulsa e opcional de R$ 10, processada pela App Store.
- Layout de iPad com barra lateral.
- Duração real de cada faixa.
- Correções na reprodução: a faixa recomeça ao terminar, a tela de bloqueio acompanha o progresso e os controles de próxima e anterior, e a música pausa ao receber uma ligação ou ao desconectar os fones.
- Ajustes visuais em Foco, na lista de faixas e nos cards de compositores.
- Reprodução contínua: a próxima faixa começa automaticamente.
- Retomada: o app abre na última faixa tocada.
- Barra de progresso no mini player.
- Indicação da faixa em reprodução.
- Aviso ao fim da sessão de Foco, com vibração e notificação (se permitida).
- Explorar mostra só compositores e instrumentos com obras disponíveis.

## URLs

- Suporte: `<CONFERIR — ex.: https://socialbot114-cell.github.io/musicas-para-estudar-site/>`
- Política de privacidade: `<CONFERIR — precisa estar publicada antes da revisão>`

## Privacidade

Selecione `Data Not Collected`. O app não coleta, transmite, vende, compartilha ou usa dados pessoais. Não há conta, SDK de anúncio, analytics, rastreamento ou backend. A reprodução musical não exige rede; compras opcionais são processadas pela App Store quando há conexão.

## Conformidade de exportação

Declare que o app não usa criptografia além da padrão do sistema (o projeto já declara `ITSAppUsesNonExemptEncryption = false`).

## Notas de revisão

Olá,

O Músicas para Estudar é um reprodutor de música clássica totalmente offline para foco e estudo.

Para testar:

1. Abra o app.
2. Na aba Início, toque no destaque "Foco profundo" ou em uma coleção em "Momentos".
3. Toque em uma obra para abrir o player.
4. Use os controles de reprodução e o progresso.
5. Abra a aba Explorar para buscar e filtrar por categoria.
6. Abra a aba Foco para usar o timer.
7. Em Biblioteca, veja a opção de contribuição avulsa e opcional para apoiar o app. O preço é exibido pela App Store.
8. Toque em `Contribuir`, confirme a compra sandbox de R$ 10,00 e, quando aplicável, teste `Restaurar compra`.

Não é necessário criar conta ou conceder permissões. A música funciona offline; a contribuição opcional é processada pela App Store e requer conexão. Não há anúncios, rastreamento ou conteúdo que exija autenticação. As gravações são de domínio público com origem verificada.

Antes do reenvio, vincule o IAP `musicapara.estudar.donation.r10` (status informado: `Pronto para revisão`) à versão 1.1 e anexe em `App Review Information` uma gravação feita em aparelho físico que comece na tela de Início e mostre os recursos principais e uma compra sandbox concluída.

Obrigado.

## Screenshots

Pasta: `store-kit/screenshots/`

- `iphone/` — 3 imagens 1284×2778 (slot 6,7").
- `ipad/` — 3 imagens 2048×2732 (slot 12,9").

Ordem recomendada:

1. Início (home editorial).
2. Explorar (grid com busca e filtros).
3. Player (obra em reprodução).
