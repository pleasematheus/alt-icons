# Experimento do parser de ícones

O parser usa `file_entry_offset` para obter a posição de cada entrada e o fim do
diretório. O cabeçalho ocupa 6 bytes, cada entrada ocupa 16 bytes e o índice é um
`u16`. A especificação usa `6 + 16 × índice`, com offsets de 6 a 1.048.566
bytes. [Formato ICO da Microsoft](https://devblogs.microsoft.com/oldnewthing/20101018-00/?p=12513)

O script executa a bateria primeiro no `gorust`. Em seguida, compila o mesmo
programa com `rustc` e compara a saída. A bateria cobre 65.536 índices, os dois
ícones da demonstração, diretórios de recursos PE, casos rejeitados pelo parser
e valores-limite. O teste de regressão monta um grupo com 65.535 imagens e
verifica que a limpeza preserva todos os IDs. Ao manter 65.534 imagens, só o
ID 65.535 deve ser removido. A suíte do projeto executa o mesmo teste.

O resultado e os diagnósticos do `rustc` são a referência. Uma falha ou
divergência do `gorust` fica registrada para análise. O script sempre passa
pela compilação com `rustc`, e uma falha da referência encerra a execução.

O `ohmyrust audit` examina a crate `alt-icons`. O script registra o código de
saída `2` da auditoria e segue para a prova.

## Resultados registrados

No WSL, o `gorust` (`f44e4e8`) e o `rustc` 1.100.0 produziram a mesma saída
depois da correção. Antes dela, o teste de regressão causou um `panic` por
estouro nos dois. A suíte do Windows passou em série com 12 testes unitários,
11 testes de integração e um doctest. O teste de arquivos `.old` falhou em uma
execução paralela e passou na execução em série. A regressão também passou em
`release`.

O `ohmyrust` 0.5.0 auditou nove arquivos e registrou 25 ocorrências de regras
com severidade de erro e 11 avisos. O Anneal 0.2.0-alpha.18, com Lean 4.35.0,
retornou `selected_unit_verified` para os sete auxiliares de layout e para
`int_resource`.

### Tempos medidos no WSL

Medianas de nove rodadas após o aquecimento, com `gorust` primeiro em cada
rodada. A medição precede o teste com 65.535 imagens.

| Operação | `gorust` | `rustc` |
| --- | ---: | ---: |
| Checagem do programa de comparação | 131 ms | 202 ms |
| Da fonte ao resultado do programa de comparação | 634 ms | 720 ms |
| Compilação nativa do programa reduzido com os auxiliares de layout | 394 ms | 556 ms |

Na segunda linha, `gorust run` interpreta o programa. O tempo do `rustc`
inclui a compilação nativa e a execução do binário. As medianas separadas
foram 708 ms para compilar e 13 ms para executar.

## Provas do Anneal

O Anneal captura o MIR com seu `rustc` fixado e verifica as rotinas nos arquivos
de produção, em Linux x86-64.

| Função | Propriedade verificada |
| --- | --- |
| `file_entry_offset` | Devolve `6 + 16 × índice` para todo `u16`. |
| `group_entry_offset` | Devolve `6 + 14 × índice` para todo `u16`. |
| `image_end` | Soma dois campos `u32` em `u64` com resultado exato. |
| `resource_id` | Devolve a soma módulo 65.536 na configuração de captura com checagem de overflow desativada. |
| `resource_size_is_valid` | Aceita exatamente os tamanhos positivos que cabem em `isize`. |
| `decode_le_u16` | Combina dois bytes na ordem little-endian. |
| `decode_le_u32` | Combina dois valores `u16` na ordem little-endian. |
| `int_resource` | Converte todo `u16` para o endereço numérico correspondente e preserva a memória do chamador. A prova usa o perfil V2 com `panic = abort`. |

A prova dos leitores cobre a decodificação dos valores. Os testes de execução
cobrem a leitura dos bytes, as verificações do parser e a montagem do
diretório PE. A conversão `int_resource` é verificada até o retorno do ponteiro.
As chamadas Win32 são exercitadas pela suíte Windows do projeto.

O capturador desta versão recusou os corpos completos de `parse`, `group_directory`
e `referenced_ids`. Os diagnósticos incluem closures, iteradores e chamadas ao
`core` fora do perfil suportado. Os acessos por slice em `u16` e `u32` foram
capturados no perfil V2 e exercitados na comparação. A prova integrada cobre os
decodificadores escalares que essas funções chamam.

## Executar no WSL

Na raiz do repositório, execute este comando com `gorust`, Rust, `ohmyrust` e
`cargo-anneal` disponíveis.

```bash
bash experiments/ico-layout/run.sh
```

O script procura o `gorust` em `~/go-rust/bin/gorust`. Defina `GORUST_BIN` para
usar outro caminho. Cada execução grava as versões, a comparação, o relatório da
auditoria e os recibos do Anneal em `target/ico-layout-experiment/run.*`.

## Preparar o cache em outro WSL

Use uma distribuição Linux x86-64 com Rust e Cargo. Estes comandos instalam as
versões usadas no experimento em `~/.cache/alt-icons-experiment`. O pacote de
ferramentas do Anneal ocupa cerca de 3,6 GiB após a extração.

```bash
cache="$HOME/.cache/alt-icons-experiment"
export PATH="$cache/tools/bin:$HOME/.cargo/bin:$PATH"
export XDG_CACHE_HOME="$cache/xdg"
cargo install --locked --root "$cache/tools" --version '=0.5.0' ohmyrust
cargo install --locked --root "$cache/tools" --version '=0.2.0-alpha.18' cargo-anneal
cargo anneal setup </dev/null
```
