# Notas de revisão: Músicas para Estudar (versão 1.1)

Este arquivo tem duas partes para revisão: a versão em inglês (para o revisor) e a versão em português (para a equipe). A seção final, "Pendências internas", não deve ser colada no App Store Connect.

---

## English (for App Review)

**What the app is.** Músicas para Estudar is a free, offline classical music player for focus and study. There is no account, no sign-in and no sign-up.

**Offline, on-device content.** All 50 recordings are bundled in the app. Playback needs no internet connection. Nothing is downloaded, and no content is behind a login.

**Quick test (about 3 minutes, no account needed)**
1. Início (Home): tap the featured card or any track to open the player. Playback starts.
2. Player: play/pause, previous/next, shuffle, repeat, favorite and queue. The "⋯" button opens the queue and "Informações e créditos" (work, composer, license and a link to the source recording).
3. Explorar (Explore): search, and filter by category, composer or instrument.
4. Foco (Focus): choose 25, 50 or 90 minutes, pick an object, and tap "Começar" (Start). "Pausar" (Pause) pauses the countdown, and "Reiniciar" (Reset) appears when paused to restart it.
5. Biblioteca (Library) → "Créditos e direitos" (Credits and rights): lists each track with its license.

**Optional contribution (in-app purchase).**
- Where: the Biblioteca (Library) tab, section "Apoie o app" (Support the app). The "Restaurar compra" (Restore purchase) button restores it.
- Product: `musicapara.estudar.donation.r10`, non-consumable, R$ 10,00. The App Store shows the localized price.
- It is a one-time, optional contribution. It does not unlock content or features; the app works the same with or without it.
- If StoreKit returns no product in your environment, the section shows that the contribution is unavailable. The rest of the app is not affected.

**Permissions.** The app requests no permissions at launch. The only system prompt is an optional notification permission for the end-of-session alert. It is requested only when you tap "Começar" in Foco. If you decline, the timer works normally.

**Background audio.** Playback continues with the screen locked (background audio mode). It pauses during calls and when headphones disconnect.

**Privacy.** The app collects no data. It has no ads, no analytics, no tracking and no third-party SDKs (only Apple frameworks). The privacy manifest declares no tracking and no collected data.

**Content and rights.** The 50 tracks are recordings of public-domain compositions. Each track lists its license (Public domain or CC0) and a link to its source file. Full credits are in Biblioteca → Créditos e direitos. For any rights question, please use the App Review message thread.

---

## Português (para a equipe)

**O que é o app.** Músicas para Estudar é um reprodutor gratuito e offline de música clássica para foco e estudo. Não há conta, login nem cadastro.

**Conteúdo offline, no aparelho.** As 50 gravações estão empacotadas no app. A reprodução não precisa de internet. Nada é baixado, e nenhum conteúdo fica atrás de login.

**Teste rápido (cerca de 3 minutos, sem conta)**
1. Início: toque no destaque ou em qualquer faixa para abrir o player. A reprodução começa.
2. Player: play/pausa, anterior/próxima, aleatório, repetir, favorito e fila. O botão "⋯" abre a fila e "Informações e créditos" (obra, compositor, licença e link para a gravação-fonte).
3. Explorar: busca, e filtro por categoria, compositor ou instrumento.
4. Foco: escolha 25, 50 ou 90 minutos, escolha um objeto e toque em "Começar". "Pausar" pausa a contagem, e "Reiniciar" aparece quando pausado para recomeçar.
5. Biblioteca → "Créditos e direitos": lista cada faixa com a licença.

**Contribuição opcional (compra no app).**
- Onde: aba Biblioteca, seção "Apoie o app". O botão "Restaurar compra" restaura a compra.
- Produto: `musicapara.estudar.donation.r10`, não consumível, R$ 10,00 (o preço exibido é o da App Store).
- É uma contribuição avulsa e opcional. Não libera conteúdo nem recursos; o app funciona igual com ou sem ela.
- Se o StoreKit não devolver o produto no ambiente do revisor, a seção mostra que a contribuição está indisponível. O restante do app não é afetado.

**Permissões.** O app não pede permissões na abertura. O único aviso do sistema é a permissão opcional de notificação para o fim da sessão de Foco, pedida só ao tocar em "Começar". Se for negada, o timer funciona normalmente.

**Áudio em segundo plano.** A reprodução continua com a tela bloqueada (modo de áudio em segundo plano). Pausa durante ligações e quando os fones são desconectados.

**Privacidade.** O app não coleta dados, não tem anúncios, analytics, rastreamento nem SDKs de terceiros (só frameworks da Apple). O manifesto de privacidade declara zero rastreamento e zero dados coletados.

**Conteúdo e direitos.** As 50 faixas são gravações de composições em domínio público. Cada faixa mostra a licença (Public domain ou CC0) e um link para o arquivo-fonte. Os créditos completos estão em Biblioteca → Créditos e direitos. Para qualquer dúvida de direitos, use o canal de mensagens da revisão da App Store.

---

## Pendências internas (não colar no App Store Connect)

- URL de suporte e política de privacidade ainda não confirmadas em `store-kit/APP_STORE.md` (linhas 74-75). Nenhuma URL foi inventada aqui; preencha somente com URLs publicadas e verificadas.
- Confirmar no App Store Connect que o IAP `musicapara.estudar.donation.r10` está vinculado à versão 1.1 e enviado junto do build. Sem isso, o revisor não encontra nem testa a compra.
- Remover das notas antigas de `APP_STORE.md` (linhas 85-106) a referência à seção "Momentos" (que não existe no app) e a instrução interna "Antes do reenvio, vincule...". Use este arquivo como fonte das notas.
- Corrigir no catálogo os metadados em desacordo com a gravação-fonte antes de enviar: `piano_dormir__frederic_chopin_noturno_op_9`, `foco_profundo__frederic_chopin_noturno_op_9_n_2`, `classica_leitura__wolfgang_a_mozart_concerto_para_clarinete_`, `piano_dormir__felix_mendelssohn_sobre_asas_da_cancao` e `foco_profundo__wolfgang_a_mozart_concerto_n_21_andante`. Os títulos não batem com o arquivo de origem indicado em `sourceUrl`.
- Confirmar o copyright (`APP_STORE.md` linha 17, ainda com `<CONFERIR titular>`).
