# iOS foundation

Generated with XcodeGen for App Store ID `6813681353` and bundle `br.com.musicaspara.estudar`.

The product shell lists and plays only recordings marked `approved`. The bundled catalog contains 50 approved recordings, each with a verified source URL, license, territory, verification date and a SHA-256 hash of the exact bundled file. Composition age, filenames, hashes, and artwork are not evidence of recording rights; approval is based on recorded rights evidence per track.

On macOS with XcodeGen installed:

```bash
xcodegen generate --spec ios/project.yml
xcodebuild -project MusicasParaEstudar.xcodeproj -scheme MusicasParaEstudar test
```

Run `python3 ios/Scripts/validate_artwork.py` from the repository root to verify the optimized asset catalog. Run `python3 ios/Scripts/validate_catalog.py --distribution` before creating any distributable archive.

## Contribuição opcional

O app oferece uma contribuição avulsa não consumível pelo StoreKit 2. O Product ID exato cadastrado no App Store Connect é `musicapara.estudar.donation.r10` (não derivar do Bundle ID); configure o produto como **Não consumível**, com preço de R$ 10,00 e localização em português do Brasil. O app consulta esse ID, exibe o preço localizado da App Store, reconhece uma compra anterior e oferece restauração. A compra pode ser feita uma vez por Apple ID.

`StoreKit/Donation.storekit` espelha o Product ID e o tipo Não consumível. `python3 ios/Scripts/validate_catalog.py` compara esse contrato com o identificador usado pelo app antes do archive. A configuração local não comprova que o produto está disponível no App Store Connect; valide a compra real com um Apple ID sandbox em aparelho físico.

Para a versão 1.1, mantenha `MARKETING_VERSION` em `1.1`. Os builds 17 e 18 foram ao TestFlight; os builds 19 e 20 falharam por capacidade de runner. No fluxo GitHub Actions (`ios-release.yml`), o número do build é o número da execução (`github.run_number`), aplicado automaticamente ao `CURRENT_PROJECT_VERSION` do archive; ele sempre cresce, então o build enviado nunca repete um número anterior.
