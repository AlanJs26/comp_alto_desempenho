# Relatório Parcial - Versão 1: Paralelização da Solução Base (OpenMP)

## 1. Objetivo
Implementar a **Versão 1** do projeto da disciplina, que consiste na paralelização com **OpenMP** do programa sequencial base fornecido (`busca-cadeia.c`). 

O foco desta versão é preservar a essência algorítmica do código original (leitura com `fgets`, busca linha a linha e retrocesso com `fseek`), distribuindo o trabalho de forma balanceada e correta entre múltiplas threads.

---

## 2. Problemas Identificados e Soluções Implementadas

### Problema 2.1: Concorrência no Descritor de Arquivo `FILE*`
* **Causa:** No código original, `FILE *f2` era uma variável global. Se múltiplas threads chamassem `fgets` e `fseek` concorrentemente sobre o mesmo `FILE*`, ocorreria corrupção de memória e disputa pelos *buffers* internos do `stdio`.
* **Solução:** O arquivo padrão `arquivo1` é carregado sequencialmente na inicialização na matriz compartilhada `sequencia_busca` (acesso apenas de leitura). Para o processamento de `arquivo2`, cada thread abre seu próprio descritor independente (`my_f2 = fopen(arq2, "r")`) e o fecha ao final da região paralela.

---

### Problema 2.2: Quebra de Linhas no Meio do Bloco (Teste Adicional 1)
* **Causa:** Ao particionar `arquivo2` em $P$ fatias iguais por deslocamento de bytes (`target = t * (arq2_size / P)`), o corte frequentemente cai no meio de uma linha. No caso do `arquivo2-t1`, a divisão com 4 threads corta exatamente na linha 96 antes de `AACCC\n`. Se a Thread 1 iniciasse a leitura naquele byte, o `fgets` leria apenas o fragmento `AACCC\n`, que coincidia exatamente com a linha 0 de `arquivo1-t1`, gerando uma **ocorrência falsa** (totalizando 16 em vez de 15).
* **Solução:** Implementou-se um algoritmo de **alinhamento de fronteiras por linha**:
  - Para a Thread 0, o início é o byte 0.
  - Para cada Thread $t > 0$, verifica-se o byte anterior ao deslocamento calculado (`target - 1`). Se for `\n`, o corte já coincidiu com o início de linha. Caso contrário, o ponteiro é avançado com `fgetc` até consumir o próximo `\n`. O byte seguinte ao `\n` torna-se a fronteira real `start_pos[t]`.

---

### Problema 2.3: Ocorrências que Cruzam a Fronteira entre Threads (Teste Adicional 2)
* **Causa:** No `arquivo2-t2`, o padrão possui 4 linhas. Uma das ocorrências possui as linhas 109 e 110 no final do bloco da Thread 0 e as linhas 111 e 112 no início do bloco da Thread 1. Se cada thread for restrita a ler apenas dentro da sua fatia, a Thread 0 seria interrompida no meio da verificação e a Thread 1 começaria na linha 111 (que não casa com a linha 0 do padrão), perdendo a ocorrência (totalizando 20 em vez de 23).
* **Solução:** 
  - Cada thread $t$ é responsável por **iniciar** buscas para linhas cujo início esteja no intervalo $[start\_pos[t], start\_pos[t+1])$.
  - Porém, ao iniciar o casamento de uma sequência que cruza a fronteira, a thread tem **permissão para avançar além de $start\_pos[t+1]$** para ler as linhas subsequentes e completar o casamento.
  - Como a Thread $t+1$ só inicia buscas para linhas que começam a partir de $start\_pos[t+1]$, não há risco de duplicidade nem de perda de ocorrências.

---

### Problema 2.4: Acumulação Segura do Contador Global
* **Solução:** O total de ocorrências é acumulado utilizando a cláusula nativa `reduction(+:ocorrencias)` do OpenMP, eliminando qualquer contenção de seções críticas ou travas explícitas.

---

## 3. Validação Experimental e Testes de Corretude

Todos os testes foram executados comparando o binário paralelo `busca-cadeia-omp` com a saída do algoritmo sequencial original e com os resultados esperados especificados nos documentos oficiais:

| Arquivo 1 | Arquivo 2 | Threads | Ocorrências Esperadas | Ocorrências Obtidas | Status |
| :--- | :--- | :---: | :---: | :---: | :---: |
| `arquivo1-t1` | `arquivo2-t1` | 4 | **15** | **15** | **Aprovado** |
| `arquivo1-t2` | `arquivo2-t2` | 4 | **23** | **23** | **Aprovado** |
| `arquivo1` | `arquivo2-0` | 4 | **7** | **7** | **Aprovado** |
| `arquivo1b` | `arquivo2b` | 4 | **3** | **3** | **Aprovado** |
| `arquivo1` | `arquivo2-0x1000` | 4 | **7.000** | **7.000** | **Aprovado** |
| `arquivo1` | `arquivo2-0x100000` | 4 | **700.000** | **700.000** | **Aprovado** |

---

## 4. Desempenho e Escalabilidade Preliminar

Testes de tempo no arquivo expandido $\times 1.000$ ($\approx 4{,}6\text{ MB}$):

| Configuração | Tempo Médio (s) | *Speedup* |
| :--- | :---: | :---: |
| Sequencial Base | 0,008821 s | 1,00x |
| OpenMP (1 thread) | 0,006917 s | 1,27x |
| OpenMP (2 threads) | 0,003744 s | 2,35x |
| OpenMP (4 threads) | 0,002033 s | 4,33x |
| OpenMP (8 threads) | 0,001628 s | 5,41x |

No arquivo expandido $\times 100.000$ ($\approx 460\text{ MB}$):
* **Sequencial Base:** 0,6617 s
* **OpenMP (4 threads):** 0,1918 s $\longrightarrow$ ***Speedup* de $3{,}45\times$**

---

## 5. Próximos Passos (Transição para a Versão 2)
Embora a Versão 1 atinja boa escalabilidade, o código ainda sofre com:
1. Overhead de chamadas de biblioteca `fgets` e `fseek` linha por linha via `stdio`.
2. E/S síncrona com alto tráfego de ponteiros em disco.
3. Comparações ingênuas caractere por caractere.

Na **Versão 2**, desenvolveremos uma nova arquitetura sequencial focada em leitura em memória (mapeamento `mmap` ou grandes buffers em RAM) e casamento otimizado de cadeias.
