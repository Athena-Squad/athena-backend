# 🏋️‍♂️ Athena - Sistema de Gestão Esportiva e Evolução Física

> Um produto escalável desenvolvido para modernizar e centralizar o acompanhamento de treinos em academias e consultorias esportivas.

## 📌 Sobre o Projeto
O mercado de academias e *personal trainers* sofre frequentemente com a desorganização de dados, utilizando papéis, planilhas avulsas e mensagens de texto para gerenciar fichas de treino. 

O **Athena** nasce com o objetivo de solucionar essa dor real, oferecendo uma plataforma centralizada onde professores podem prescrever treinos e alunos podem registrar a execução diária, gerando um histórico seguro e métricas de evolução.

## 🚀 Funcionalidades do MVP (Produto Mínimo Viável)
- **Gestão de Perfis:** Autenticação e divisão de permissões (Professor vs. Aluno).
- **Prescrição de Treinos:** Interface para criação de fichas com exercícios, séries e repetições.
- **Registro de Execução:** Painel interativo para o aluno marcar treinos concluídos e registrar frequência.

## 🛠️ Stack Tecnológica e Arquitetura
O projeto adotou uma arquitetura ágil **Serverless/BaaS (Backend as a Service)**, eliminando a necessidade de uma API intermediária tradicional e delegando a regra de negócios de segurança diretamente para o banco de dados.

**Front-end (Client-Side):**
- HTML5, CSS3 e JavaScript (Vanilla)
- Padrão de Módulos (ES Modules)
- Hospedagem e CI/CD: **Vercel**

**Back-end & Segurança (BaaS):**
- **Supabase** (PostgreSQL Gerenciado)
- Autenticação nativa (Supabase Auth)
- Controle de acesso via **RLS (Row Level Security)**

## 🔐 Segurança do banco (RLS)
No Supabase, crie as tabelas conforme o script em
[`banco de dados/athena_modelo_logico.md`](./banco%20de%20dados/athena_modelo_logico.md)
e depois execute [`policies/athena_rls.sql`](./policies/athena_rls.sql) no SQL Editor.

As políticas limitam alunos aos próprios dados e professores aos alunos vinculados.
O cadastro de professores e a associação entre aluno e professor devem ser feitos
por um processo administrativo confiável; nunca exponha a chave `service_role`
no front-end.

## ⚙️ Como Executar Localmente
Para clonar e rodar este projeto em sua máquina, você precisará apenas do [Git](https://git-scm.com), de uma IDE como o **VS Code**, e da extensão **Live Server**.

```bash
# Clone este repositório
$ git clone https://github.com/athena-squad/athena-frontend.git

# Acesse a pasta do projeto
$ cd athena-frontend
```

**Importante:** Como o projeto utiliza o padrão de importação de módulos do JavaScript (`type="module"`), não é possível abrir o arquivo `index.html` com um duplo-clique comum. 
1. Abra a pasta no **VS Code**.
2. Clique no botão **"Go Live"** no canto inferior direito (Extensão Live Server).
3. O projeto rodará em `http://127.0.0.1:5500`.

## 🔐 Segurança do banco (RLS)
No Supabase, aplique primeiro o SQL de criação das tabelas descrito em
[`banco de dados/athena_modelo_logico.md`](./banco%20de%20dados/athena_modelo_logico.md)
e depois execute a migration
[`migrations/20261202133713_fichas_e_historico.sql`](./migrations/20261202133713_fichas_e_historico.sql)
e [`policies/athena_rls_2.sql`](./policies/athena_rls_2.sql) no SQL Editor.

As políticas dão acesso aos alunos apenas aos próprios dados e aos professores
aos alunos vinculados ou ainda sem professor, para permitir o vínculo, além do
histórico dos alunos vinculados. A trigger
`on_auth_user_created` provisiona `perfis` e, para professores, `professores`
a partir de `raw_user_meta_data`. Para impedir que o usuário se atribua o papel
de professor no cadastro, a trigger exige que `tipo_perfil='professor'` também
esteja em `raw_app_meta_data`, definido por processo confiável. Apenas o
provisionamento de professores depende de um processo confiável; o vínculo e
desvínculo de alunos podem ser feitos diretamente pelo professor autenticado
via RLS. Nunca exponha a chave `service_role` no front-end.

## 👨‍💻 Autores e Contribuições
Este projeto está sendo desenvolvido em Sprints ágeis pela equipe de Engenharia.
* **UI/UX e Telas:** Prototipação e design de interfaces implementados por Danilo.
* **Arquitetura e Refatoração:** Migração para BaaS e padronização estrutural lideradas pelo Tech Lead (Sandro).