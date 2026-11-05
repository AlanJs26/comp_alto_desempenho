# Estrutura de Diretórios e Fluxo de Trabalho Multi-Aulas

Em projetos de laboratório organizados por aula (ex.: `aula3/`, `aula4/`), siga rigorosamente a seguinte estrutura:

- `aulaX/cpar/`: Ferramentas do pré-compilador CPAR (`ccpar-2022-2`, `bib-pthreads.o`, etc.), quando aplicável.
- `aulaX/Códigos Aula XX/`: Códigos de exemplo e templates fornecidos para a aula.
- `aulaX/relatorio/`: Fonte em Typst (`relatorio.typ`), arquivos de saída `.txt` e PDF gerado (`relatorio.pdf`).
- `aulaX/respostas/`: Arquivos finais de entrega:
  - Códigos-fonte (`.cpar` ou `.c`)
  - Códigos C gerados `.c` (alvo do pré-compilador `ccpar`, sem adição de novos comentários)
  - Binários executáveis
  - Cópia atualizada do relatório em PDF (`relatorio.pdf`)

---

# Regra sobre Códigos C Gerados pelo CPAR

1. Os arquivos `.c` são alvos diretos da pré-compilação do CPAR a partir dos arquivos `.cpar`.
2. **NÃO adicione novos comentários ao código C.**
3. O `justfile` deve executar a cadeia completa CPAR -> GCC (`ccpar-2022-2 <arquivo.cpar>` e depois `gcc <arquivo.c> ...`), mantendo a geração automatizada e reprodutível.

---

# Comportamento de Microtarefas e `forall` no CPAR

1. Em um `task body`, comandos colocados **antes** ou **depois** do laço `forall` são encapsulados pelo pré-compilador CPAR em blocos executados apenas pela **thread 0** (`if (_barrier(...))`).
2. Para realizar reduções ou inicializações por thread no laço `forall`:
   - Utilize um vetor compartilhado `shared int reducao[MAX_THREADS]` inicializado no `main()` ou antes da criação da tarefa.
   - Dentro do `forall`, utilize o índice `get_mi_id()` para acumular na posição exclusiva da thread (`reducao[get_mi_id()] += ...`).

---

# Formatação e Sintaxe de Relatórios Typst

1. Em documentos Typst (`relatorio.typ`):
   - Utilize `*negrito*` com asterisco único (evitar `**` duplo).
   - Dê preferência a usar código inline com crase ``...`` ao invés de modo matemático `$...$`, exceto ao tratar de conceitos matemáticos genuínos. Para matrizes, dimensões e variáveis, utilize sempre ``...`` (ex.: `1000 x 1000`, `a[1000][1000]`).
   - Quando estiver em modo matemático (`$...$`), utilize aspas duplas `"texto"` ou `text("texto")` para rótulos/variáveis compostas (nunca sintaxe LaTeX `\text{...}`).
2. Formate os títulos dos exercícios como: `= Exercício X: #text(size: 15pt)[Título do Exercício]`.
3. Para os blocos de código com resultados de execução:
   - Exporte a saída da execução dos binários para arquivos `.txt` no diretório `relatorio/` (ex.: `saida-ex1.txt`).
   - Carregue o conteúdo no Typst via `read()` e `raw()`, por exemplo:
     ```typst
     #let saida = read("saida-ex1.txt")
     #raw(saida, block: true, lang: "saída")
     ```
   - Lembre-se de que o Typst apenas referencia arquivos situados no mesmo diretório do arquivo fonte compilado.
4. Para trechos de código inline em linguagem de programação (ex.: em C), utilize `#raw("...", lang: "c")` ao invés de crases genéricas ou modo matemático.
5. Formate o arquivo `.typ` com `typstyle -i relatorio.typ` antes de compilar com `just report`.
6. **NÃO execute `just report` ou compilação Typst dentro de sandbox**: O Typst depende de fontes instaladas localmente no sistema operacional (`/usr/share/fonts`, `~/.local/share/fonts`), portanto sempre execute o comando de compilação fora da sandbox (`BypassSandbox: true`).
