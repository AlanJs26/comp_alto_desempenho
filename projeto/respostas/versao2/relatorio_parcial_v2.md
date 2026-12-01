# Relatório Parcial - Versão 2: Nova Solução Sequencial Otimizada

## 1. Objetivo
Desenvolver e validar a **Versão 2** do projeto da disciplina: uma nova implementação sequencial (`busca-cadeia-novo.c`) projetada para mitigar os gargalos de E/S, hierarquia de memória e custo algorítmico do código base fornecido (`busca-cadeia.c`).

O objetivo é maximizar a taxa de transferência (*throughput*) no processamento de arquivos que chegam a quase $1\text{ GB}$ ($\approx 12{,}8$ milhões de linhas), servindo de alicerce para a paralelização de alto desempenho na Versão 3.

---

## 2. Diagnóstico dos Gargalos do Código Base

A análise de perfilamento (*profiling*) do código sequencial original revelou três gargalos fundamentais:

1. **Sobrecarga Massiva de E/S com `fgets`:**
   * No arquivo `arquivo2-0x200000` ($\approx 920\text{ MB}$), a função `fgets` era chamada cerca de **12,8 milhões de vezes**.
   * Cada chamada impõe custo de chamadas de biblioteca, checagem de limites de *buffer*, travas de concorrência internas da `glibc` (`flockfile`) e **duas cópias em memória** (do kernel para o buffer interno do `stdio` e deste para o buffer do usuário).
2. **Penalidade Destrutiva do `fseek` (Invalidação de Cache):**
   * Quando uma correspondência falhava após a primeira linha casada, o código executava `fseek(f2, i_seq_segunda, SEEK_SET)`.
   * Retrocessos no arquivo descartam os buffers internos da biblioteca e disparam chamadas de sistema (`lseek`), gerando penalidade severa na hierarquia de cache.
3. **Comparações Redundantes e Ineficientes:**
   * Chamadas repetitivas a `strlen` para medir tamanhos de linha e laço `for` comparando caractere por caractere manualmente.

---

## 3. Estratégias e Arquitetura da Nova Versão

A nova versão sequencial foi desenhada sobre quatro pilares técnicos:

### A. E/S de Cópia Zero com `mmap` e `madvise`
* Substituição de descritores de arquivo de alto nível (`FILE*`) por **mapeamento em memória virtual** (`mmap` com `MAP_SHARED | MAP_POPULATE`).
* O arquivo alvo reside diretamente no espaço de endereçamento virtual do processo, permitindo acesso imediato aos dados sem cópias intermediárias em espaço de usuário (*Zero-Copy*).
* A chamada `madvise((void *)text, arq2_size, MADV_SEQUENTIAL | MADV_WILLNEED)` instrui o kernel do Linux a ativar a leitura antecipada agressiva (*readahead*) via DMA em segundo plano, saturando a largura de banda do barramento de memória.
* **Retrocesso (*backtracking*) Instantâneo:** Voltar para a linha seguinte após uma falha de casamento deixa de ser uma chamada de sistema e passa a ser uma atribuição direta de registrador (`p = nl + 1;`), consumindo apenas 1 ciclo de clock.

### B. Pré-computação de Metadados do Padrão
* Na inicialização, lê-se `arquivo1` pré-calculando:
  * O comprimento exato de cada linha do padrão (`pat_len[l]`).
  * O primeiro caractere de cada linha (`pat_first[l]`).

### C. Varredura com Descarte Rápido em $O(1)$ e Aceleração SIMD (`memchr`)
Aproveitando as propriedades do alfabeto genômico restrito (A, C, G, T):
1. **Filtro Rápido de 1º Caractere ($O(1)$):**
   * Se `*p != pat_first[0]`, a linha atual jamais casará com o início do padrão (ocorre em $\approx 75\%$ das linhas).
   * A linha é imediatamente descartada saltando até o próximo caractere `\n` via `memchr(p, '\n', end - p)`.
   * Na `glibc`, `memchr` é implementado em código assembly com instruções vetoriais SIMD (AVX2/SSE), processando **32 a 64 bytes por ciclo de clock**.
2. **Filtro de Comprimento ($O(1)$):**
   * Se o primeiro caractere coincidiu, calcula-se o comprimento da linha `cur_len` até o próximo `\n`. Se `cur_len != pat_len[l]`, a linha é descartada sem necessidade de comparar seu conteúdo.
3. **Comparação de Linhas com `memcmp`:**
   * Apenas quando tamanho e primeiro caractere coincidem, executa-se `memcmp`, que também aproveita registradores vetoriais da CPU.
4. **Respeito à Não Sobreposição:**
   * Ao encontrar um casamento completo das $M$ linhas, o ponteiro avança diretamente para o final da ocorrência (`p = cur;`), respeitando rigorosamente as regras do projeto.

---

## 4. Testes de Corretude

Todos os testes de conformidade foram validados com precisão absoluta:

| Arquivo 1 | Arquivo 2 | Ocorrências Esperadas | Ocorrências Obtidas | Status |
| :--- | :--- | :---: | :---: | :---: |
| `arquivo1-t1` | `arquivo2-t1` | **15** | **15** | **Aprovado** |
| `arquivo1-t2` | `arquivo2-t2` | **23** | **23** | **Aprovado** |
| `arquivo1` | `arquivo2-0` | **7** | **7** | **Aprovado** |
| `arquivo1b` | `arquivo2b` | **3** | **3** | **Aprovado** |
| `arquivo1` | `arquivo2-0x1000` | **7.000** | **7.000** | **Aprovado** |
| `arquivo1` | `arquivo2-0x100000` | **700.000** | **700.000** | **Aprovado** |
| `arquivo1` | `arquivo2-0x200000` | **1.400.000** | **1.400.000** | **Aprovado** |

---

## 5. Avaliação Comparativa de Desempenho (Base Sequencial vs Versão 2)

| Tamanho de Arquivo | Tempo Sequencial Base | Tempo Versão 2 (Otimizada) | Ganho de Desempenho (*Speedup*) |
| :--- | :---: | :---: | :---: |
| `arquivo2-0x1000` ($\approx 4{,}6\text{ MB}$) | 0,008821 s | **0,001126 s** | **$7{,}83\times$ mais rápido** |
| `arquivo2-0x100000` ($\approx 460\text{ MB}$) | 0,661712 s | **0,077160 s** | **$8{,}58\times$ mais rápido** |
| `arquivo2-0x200000` ($\approx 920\text{ MB}$) | 1,324100 s | **0,152205 s** | **$8{,}70\times$ mais rápido** |

> **Conclusão:** Apenas com as otimizações sequenciais de E/S em memória virtual (`mmap`), descarte rápido e vetorização SIMD, a aplicação processa o arquivo de quase **1 Gigabyte em apenas 0,15 segundos** em um único núcleo de CPU.

---

## 6. Próximo Passo: Versão 3
Na **Versão 3**, aplicaremos OpenMP sobre esta estrutura `mmap`. Como o ponteiro de memória mapeada é estritamente de leitura, o particionamento entre threads será livre de contenção de descritores de arquivo, prometendo tempos de execução ainda menores.
