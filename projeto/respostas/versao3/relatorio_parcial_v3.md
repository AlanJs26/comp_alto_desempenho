# Relatório Parcial - Versão 3: Paralelização da Nova Solução com OpenMP

## 1. Objetivo
Implementar e validar a **Versão 3** do projeto da disciplina (`busca-cadeia-novo-omp.c`): a paralelização com **OpenMP** da nova arquitetura desenvolvida na Versão 2. 

O foco é alavancar a infraestrutura de **cópia zero em memória virtual (`mmap`)**, combinando o particionamento equilibrado entre threads com instruções vetoriais SIMD para atingir o ápice de desempenho e escalabilidade.

---

## 2. Arquitetura e Decisões de Projeto

### A. Mapeamento Único Compartilhado (Zero Contenção de E/S)
* Ao contrário da Versão 1 (onde cada thread precisava abrir um arquivo via `fopen`), na Versão 3 o arquivo alvo é mapeado em memória virtual **uma única vez** antes da região paralela (`PROT_READ`).
* Como a memória mapeada é estritamente de leitura, **todas as threads OpenMP compartilham o mesmo ponteiro base (`const char *text`)**.
* Não há descritores de arquivos duplicados, não há chamadas de sistema no laço de busca e não há qualquer trava (*mutex*) ou contenção de barramento de E/S.

### B. Particionamento e Alinhamento por Linha
* O espaço de endereçamento de `arquivo2` ($0 \dots \text{arq2\_size}$) é dividido em $P$ blocos contíguos de ponteiros `[start_ptr[t], start_ptr[t+1])`.
* Para toda thread $t > 0$, o ponteiro é ajustado para o início real da linha: se o byte anterior não for `\n`, utiliza-se `memchr` para avançar até o próximo `\n` e posicionar o ponteiro no primeiro caractere da linha seguinte.
* Isso garante que nenhuma thread inicie no meio de uma linha, prevenindo falsos positivos (como os do Teste Adicional 1).

### C. Tratamento Robusto de Fronteiras (Teste Adicional 2)
* Uma thread $t$ é responsável por **iniciar** a busca apenas para candidatos cujo primeiro caractere esteja dentro do seu intervalo `[start_ptr[t], start_ptr[t+1])`.
* Caso um casamento multilinha comece no final do bloco da thread e se estenda além de `start_ptr[t+1]`, a thread tem **permissão de prosseguir a leitura** até concluir o casamento ou falhar.
* Essa permissão assegura que padrões que cruzam a fronteira entre blocos sejam contabilizados integralmente (como no Teste Adicional 2).

### D. Redução Paralela sem Falso Compartilhamento
* O total de ocorrências é agregado através da cláusula `reduction(+:ocorrencias)` do OpenMP. Cada thread mantém seu acumulador em registrador/pilha local, eliminando qualquer *false sharing* em linhas de cache.

---

## 3. Testes de Corretude

Todos os testes exigidos foram executados com 4 threads e validados com 100% de precisão:

| Arquivo 1 | Arquivo 2 | Threads | Ocorrências Esperadas | Ocorrências Obtidas | Status |
| :--- | :--- | :---: | :---: | :---: | :---: |
| `arquivo1-t1` | `arquivo2-t1` | 4 | **15** | **15** | **Aprovado** |
| `arquivo1-t2` | `arquivo2-t2` | 4 | **23** | **23** | **Aprovado** |
| `arquivo1` | `arquivo2-0` | 4 | **7** | **7** | **Aprovado** |
| `arquivo1b` | `arquivo2b` | 4 | **3** | **3** | **Aprovado** |
| `arquivo1` | `arquivo2-0x1000` | 4 | **7.000** | **7.000** | **Aprovado** |
| `arquivo1` | `arquivo2-0x100000` | 4 | **700.000** | **700.000** | **Aprovado** |
| `arquivo1` | `arquivo2-0x200000` | 4 | **1.400.000** | **1.400.000** | **Aprovado** |

---

## 4. Comparativo Global dos 4 Programas

Desempenho no arquivo expandido $\times 100.000$ ($\approx 460\text{ MB}$, $700.000$ ocorrências):

| Versão | Descrição | Threads | Tempo de Execução | *Speedup* Global |
| :--- | :--- | :---: | :---: | :---: |
| **Base Sequencial** | `busca-cadeia.c` (`fgets` / `fseek`) | 1 | 0,6617 s | 1,00x |
| **Versão 1** | Base Paralelizada com OpenMP | 4 | 0,1918 s | 3,45x |
| **Versão 2** | Novo Sequencial (`mmap` + SIMD) | 1 | 0,0771 s | 8,58x |
| **Versão 3** | **Novo Paralelizado com OpenMP** | 4 | **0,0349 s** | **$18{,}96\times$** |

---

## 5. Análise de Escalabilidade com Múltiplas Threads (Versão 3)

No arquivo máximo $\times 200.000$ ($\approx 920\text{ MB}$, $1.400.000$ ocorrências):

| Threads OpenMP | Tempo Médio (s) | *Speedup* em Relação a 1 Thread | *Speedup* em Relação à Base Sequencial |
| :---: | :---: | :---: | :---: |
| **1 thread** | 0,1516 s | 1,00x | 8,73x |
| **2 threads** | 0,0936 s | 1,62x | 14,14x |
| **4 threads** | 0,0659 s | 2,30x | 20,09x |
| **8 threads** | **0,0645 s** | **2,35x** | **$20{,}52\times$** |

> **Conclusão:** O processamento completo de quase **1 Gigabyte com 1,4 milhão de ocorrências** foi concluído em apenas **$64$ milissegundos**, demonstrando ganho superior a $20\times$ em relação ao código base da disciplina.
