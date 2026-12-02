# Dicionário de Dados — Projeto Athena

**Tarefa Banco 2 (#8)** · SGBD: PostgreSQL (Supabase)

Este documento descreve, tabela por tabela, quais campos são **obrigatórios (NOT NULL)**, quais são **únicos (UNIQUE)** e quais são **chaves estrangeiras (FK)**. A tabela `auth.users` é gerenciada pelo Supabase Auth e aparece apenas como referência. Todas as tabelas de negócio ficam no schema `public`.

- **Ligação com a autenticação:** `perfis.auth_id` referencia `auth.users(id)` com `ON DELETE CASCADE`. A relação é 1:1, garantida por `UNIQUE`. O `id` próprio de `perfis` foi mantido porque o diagrama de classes tem `id` e `auth_id` como atributos separados.
- **Herança `Perfil` → `Professor` / `Aluno`:** uma tabela por subtipo. A PK de cada subtipo é também FK para `perfis`. Isso permite `cref NOT NULL` para professores sem deixar colunas nulas para alunos.
- **`alunos.professor_id` é opcional:** o aluno se cadastra sozinho (RF01) e só depois é vinculado por um professor (RF02).
- **Múltiplas fichas ativas:** cada ficha pode ser associada opcionalmente a um dia da semana e ordenada dentro da lista de fichas.
- **Histórico no nível do exercício:** o diagrama de atividades marca "concluído" exercício a exercício (RF05). A frequência (RF06) sai de `COUNT(DISTINCT data_execucao)`.
- **Preservação do histórico:** se uma ficha for excluída (RF03), `ficha_id` e `exercicio_id` do histórico viram `NULL` (`ON DELETE SET NULL`) e `nome_exercicio` guarda uma cópia do nome.

## Legenda

| Termo | Significado |
|---|---|
| **PK** | Chave primária: identifica cada linha da tabela. É sempre obrigatória e única. |
| **NOT NULL** | Campo obrigatório: não pode ficar vazio. |
| **UNIQUE** | Campo único: o valor não pode se repetir entre linhas. |
| **FK** | Chave estrangeira: o valor precisa existir na tabela referenciada. |
| **CHECK** | Regra de validação sobre o valor (ex.: maior que zero). |
| **ON DELETE** | O que acontece quando o registro referenciado é excluído (veja a tabela de resumo no fim). |
| **RLS** | Row Level Security: regras que dizem quais linhas cada usuário pode ler ou alterar. |
| **SECURITY DEFINER** | Função que roda com as permissões de quem a criou, e não de quem a chamou. |

---

## 1. perfis

Centraliza os dados dos usuários autenticados no sistema. O perfil é criado automaticamente por um *trigger* em `auth.users` (função `provision_auth_user()`), sem precisar de `service_role` no fluxo de cadastro.

| Campo | Tipo | NOT NULL | UNIQUE | FK | Observações |
|---|---|---|---|---|---|
| `id` | uuid | Sim | Sim (PK) | — | Gerado automaticamente (`gen_random_uuid()`). |
| `auth_id` | uuid | Sim | Sim | `auth.users(id)` | Liga o perfil ao login do Supabase Auth (relação 1:1). |
| `nome_completo` | text | Sim | — | — | Nome completo do usuário. |
| `tipo_perfil` | enum (`professor`, `aluno`) | Sim | — | — | Define o nível de acesso (RF01). |
| `criado_em` | timestamptz | Sim | — | — | Padrão: `now()`. |

## 2. professores

Informações específicas dos educadores físicos. Cada professor é, antes, um perfil. O provisionamento de professores continua sendo **administrativo** (usa `service_role`).

| Campo | Tipo | NOT NULL | UNIQUE | FK | Observações |
|---|---|---|---|---|---|
| `perfil_id` | uuid | Sim | Sim (PK) | `perfis(id)` | A chave primária é também chave estrangeira. |
| `cref` | text | Sim | Sim | — | Registro profissional (CREF). Não pode se repetir. |

## 3. alunos

Informações específicas dos praticantes de treino. Cada aluno é, antes, um perfil.

| Campo | Tipo | NOT NULL | UNIQUE | FK | Observações |
|---|---|---|---|---|---|
| `perfil_id` | uuid | Sim | Sim (PK) | `perfis(id)` | A chave primária é também chave estrangeira. |
| `professor_id` | uuid | **Não** | — | `professores(perfil_id)` | Opcional **de propósito**: `professor_id IS NULL` representa a **fila de alunos disponíveis para vinculação**. O aluno se cadastra sozinho (RF01) e fica nessa fila até um professor assumi-lo (RF02). |
| `objetivo` | text | **Não** | — | — | Descrição livre do objetivo do aluno. |

**Como funciona o vínculo (via RLS, sem `service_role`):**

- O professor autenticado consegue **ler** os alunos com `professor_id IS NULL` (a fila).
- O professor **assume** o aluno gravando o próprio id em `professor_id`.
- O professor **desfaz** o vínculo voltando `professor_id` para `NULL`, e o aluno retorna à fila.

## 4. fichas_treino

Treinos criados pelos professores para os alunos. Um aluno pode ter **várias fichas ativas ao mesmo tempo** (por exemplo, uma por dia da semana).

| Campo | Tipo | NOT NULL | UNIQUE | FK | Observações |
|---|---|---|---|---|---|
| `id` | uuid | Sim | Sim (PK) | — | Gerado automaticamente. |
| `aluno_id` | uuid | Sim | — | `alunos(perfil_id)` | Aluno destinatário da ficha. |
| `professor_id` | uuid | Sim | — | `professores(perfil_id)` | Professor que criou a ficha. |
| `titulo` | text | Sim | — | — | Título da ficha. |
| `ativa` | boolean | Sim | — | — | Padrão: `false`. **Não é mais único por aluno:** várias fichas podem ter `ativa = true`. |
| `dia_semana` | text | **Não** | — | — | CHECK: se informado, deve ser `'domingo'`, `'segunda'`, `'terca'`, `'quarta'`, `'quinta'`, `'sexta'` ou `'sabado'`. `NULL` significa treino livre/rotativo (sem dia fixo). |
| `ordem` | smallint | Sim | — | — | Padrão: `1`. Posição da ficha entre as fichas do aluno. |
| `criado_em` | timestamptz | Sim | — | — | Padrão: `now()`. |

**Restrição removida:** o índice único parcial `uq_ficha_ativa_por_aluno` (`fichas_treino (aluno_id) WHERE ativa`) foi **excluído**. Ele limitava cada aluno a uma única ficha ativa (antigo RF04). Com a mudança, essa limitação não existe mais no banco.

## 5. exercicios

Exercícios que compõem cada ficha de treino.

| Campo | Tipo | NOT NULL | UNIQUE | FK | Observações |
|---|---|---|---|---|---|
| `id` | uuid | Sim | Sim (PK) | — | Gerado automaticamente. |
| `ficha_id` | uuid | Sim | Composta com `ordem` | `fichas_treino(id)` | Ficha à qual o exercício pertence. |
| `nome` | text | Sim | — | — | Nome do exercício. |
| `series` | int | Sim | — | — | CHECK: deve ser maior que 0. |
| `repeticoes` | text | Sim | — | — | Texto livre para aceitar repetições ("12") ou tempo ("30s"), conforme o RF03. |
| `ordem` | smallint | Sim | Composta com `ficha_id` | — | Posição do exercício na ficha. |
| `tempo_descanso_seg` | int | **Não** | — | — | Descanso em segundos (Could Have). CHECK: se informado, deve ser maior ou igual a 0. |
| `carga_sugerida` | numeric(6,2) | **Não** | — | — | Carga sugerida em kg. CHECK: se informada, deve ser maior ou igual a 0. |

**Restrição de unicidade composta:** `UNIQUE (ficha_id, ordem)` impede dois exercícios na mesma posição dentro da mesma ficha.

## 6. historico_execucoes

Registra a conclusão diária dos exercícios executados pelos alunos (RF05 e RF06). **Não existe coluna `concluido`**: a própria existência da linha já significa que o exercício foi concluído naquele dia.

| Campo | Tipo | NOT NULL | UNIQUE | FK | Observações |
|---|---|---|---|---|---|
| `id` | uuid | Sim | Sim (PK) | — | Gerado automaticamente. |
| `aluno_id` | uuid | Sim | Composta | `alunos(perfil_id)` | Aluno que realizou o exercício. |
| `ficha_id` | uuid | **Não** | — | `fichas_treino(id)` | Vira `NULL` se a ficha for excluída. |
| `exercicio_id` | uuid | **Não** | Composta | `exercicios(id)` | Vira `NULL` se o exercício for excluído. |
| `nome_exercicio` | text | Sim | — | — | Cópia do nome do exercício, para preservar o histórico mesmo se o exercício for excluído. |
| `data_execucao` | date | Sim | Composta | — | Padrão: `current_date`. |
| `carga_realizada` | numeric(6,2) | **Não** | — | — | Carga efetivamente usada pelo aluno, em kg (diferente da `carga_sugerida` do exercício). |
| `series_concluidas` | smallint | **Não** | — | — | Quantidade de séries que o aluno de fato fez. |
| `feedback_fadiga` | text | **Não** | — | — | Relato de fadiga do aluno (Should Have). |

**Restrição de unicidade composta:** `UNIQUE (aluno_id, exercicio_id, data_execucao)` impede que o **mesmo aluno** marque o **mesmo exercício** duas vezes no mesmo dia. Como `aluno_id` faz parte da combinação, **alunos diferentes podem executar o mesmo treino no mesmo dia** sem conflito.

---

## Resumo das chaves estrangeiras

| Tabela de origem | Campo | Tabela de destino | ON DELETE | Efeito na prática |
|---|---|---|---|---|
| `perfis` | `auth_id` | `auth.users(id)` | CASCADE | Excluir o usuário no Auth exclui o perfil. |
| `professores` | `perfil_id` | `perfis(id)` | CASCADE | Excluir o perfil exclui o registro de professor. |
| `alunos` | `perfil_id` | `perfis(id)` | CASCADE | Excluir o perfil exclui o registro de aluno. |
| `alunos` | `professor_id` | `professores(perfil_id)` | SET NULL | Excluir o professor devolve o aluno à fila de disponíveis (campo fica vazio). |
| `fichas_treino` | `aluno_id` | `alunos(perfil_id)` | CASCADE | Excluir o aluno exclui as fichas dele. |
| `fichas_treino` | `professor_id` | `professores(perfil_id)` | NO ACTION | **Bloqueia** a exclusão de um professor que tenha fichas criadas. |
| `exercicios` | `ficha_id` | `fichas_treino(id)` | CASCADE | Excluir a ficha exclui seus exercícios. |
| `historico_execucoes` | `aluno_id` | `alunos(perfil_id)` | CASCADE | Excluir o aluno exclui o histórico dele. |
| `historico_execucoes` | `ficha_id` | `fichas_treino(id)` | SET NULL | Excluir a ficha mantém o histórico, com `ficha_id` vazio. |
| `historico_execucoes` | `exercicio_id` | `exercicios(id)` | SET NULL | Excluir o exercício mantém o histórico, com `exercicio_id` vazio. |

---

## Segurança (RLS) e isolamento anti-recursão

As políticas de acesso ficam em `athena_rls_2.sql`.

**O problema:** as políticas de uma tabela muitas vezes precisam consultar outra tabela protegida por RLS (por exemplo, a política de `alunos` consulta `professores`, e a de `professores` consulta `perfis`). Cada consulta dispara o RLS da tabela consultada, que pode disparar outra consulta e assim por diante, até o PostgreSQL abortar com o erro de **recursão infinita** em políticas.

**A regra adotada:** as verificações que as políticas precisam fazer (como "este usuário é professor?" ou "este aluno pertence a este professor?") ficam dentro de **funções `SECURITY DEFINER` com `SET row_security = off`**. Assim:

- `SECURITY DEFINER` faz a função rodar com as permissões de quem a criou, e não do usuário que fez a requisição.
- `SET row_security = off` desliga o RLS **apenas durante a execução da função**, então a consulta interna não dispara novas políticas e o ciclo se quebra.
- A política passa a chamar a função em vez de consultar a tabela diretamente.

**Cuidado ao criar essas funções:** como elas ignoram o RLS, devem ser pequenas, retornar só o necessário (normalmente um booleano) e fixar o `search_path`, para não virarem uma brecha de acesso.

---

## Observações importantes

1. **Valores vazios em campos únicos:** no PostgreSQL, o valor `NULL` é considerado diferente de qualquer outro, inclusive de outro `NULL`. Por isso, na restrição `UNIQUE (aluno_id, exercicio_id, data_execucao)`, os registros em que `exercicio_id` virou `NULL` (exercício excluído) **não são protegidos** contra duplicidade.
2. **Hierarquia de perfis:** `professores` e `alunos` são especializações de `perfis` (um perfil base e uma tabela por tipo). Assim, `cref` é obrigatório para professores sem deixar colunas vazias para alunos.
3. **Padronização de nomes:** o diagrama de classes mistura "Registro" e "Registrar" (`consolidarRegisto()`, `registarExecucao()`). Vale uniformizar na implementação.
4. **Várias fichas ativas:** como `uq_ficha_ativa_por_aluno` foi removido, qualquer regra do tipo "só uma ficha ativa" passa a ser responsabilidade da aplicação, se ainda for desejada.

## Pendências (em revisão pela equipe)

Os pontos abaixo ainda **não** estão refletidos neste dicionário. Ele descreve o esquema atual e será atualizado se as mudanças forem aprovadas.

- [ ] **Validar o tipo de perfil:** hoje nada impede que um perfil do tipo `professor` seja inserido em `alunos` (e vice-versa). Alternativa em estudo: FK composta usando `tipo_perfil`.
- [ ] **Coerência professor–aluno–ficha:** garantir que o `professor_id` da ficha seja o mesmo professor vinculado ao aluno. Se for resolvido com FK composta, a relação `fichas_treino → alunos` muda, e o comportamento de `ON DELETE SET NULL` em `alunos.professor_id` precisa ser revisto.
- [ ] **Unicidade do histórico:** confirmar com a equipe se o cenário relatado ("dois alunos, mesmo treino, mesmo dia") realmente gera conflito, pois a restrição atual já inclui `aluno_id`.
- [ ] **Regras novas** (fora do esquema atual) ficam para uma próxima etapa.
