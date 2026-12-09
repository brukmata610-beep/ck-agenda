# CK AGENDA — pacote pronto para GitHub Actions

Este repositório contém a estrutura Flutter inicial e workflow para compilar um APK Android na nuvem usando GitHub Actions.

## Arquivos
- `lib/main.dart`: interface e integração Supabase Auth/Database.
- `supabase/migrations/001_ck_agenda.sql`: tabelas e políticas RLS.
- `.github/workflows/build-apk.yml`: compilação automática do APK.
- `pubspec.yaml`: dependências Flutter.

## Etapa A — Criar repositório pelo celular
1. Abra https://github.com/new no navegador.
2. Entre na sua conta GitHub.
3. Repository name: `ck-agenda`.
4. Marque **Private** (recomendado).
5. Toque em **Create repository**.
6. No repositório, use **Add file > Upload files** e envie o conteúdo deste ZIP descompactado, preservando as pastas.
7. Faça **Commit changes** na branch `main`.

## Etapa B — Configurar Supabase
1. Crie projeto em https://supabase.com.
2. Em Project Settings > API, copie Project URL e a chave `anon`/publishable.
3. Em Authentication > Users, crie dois usuários com e-mails que Bruno e Cláudio controlem e defina as senhas no painel.
4. Execute `supabase/migrations/001_ck_agenda.sql` no SQL Editor.
5. No final do SQL, ajuste os e-mails reais e execute os dois INSERTs de perfil. Eles vinculam os usuários Auth aos nomes `bruno` e `claudio`.

## Etapa C — Configurar secrets no GitHub
No repositório: Settings > Secrets and variables > Actions > New repository secret.
Crie:
- `SUPABASE_URL` = Project URL do Supabase.
- `SUPABASE_ANON_KEY` = chave anon/publishable do Supabase.

Use somente a chave pública anon/publishable no app. **Nunca use service_role**.

## Etapa D — Compilar APK
1. Abra a aba **Actions** do repositório.
2. Se solicitado, habilite workflows.
3. Escolha **Build CK Agenda APK**.
4. Toque em **Run workflow**.
5. Aguarde o workflow terminar com status verde.
6. Abra a execução concluída e baixe o artefato `CK-Agenda-APK`.
7. Extraia o ZIP do artefato e instale `app-release.apk` nos dois celulares.

## Limitações desta versão
Esta é uma base inicial de desenvolvimento, não um produto final validado:
- A agenda e clientes já têm operações simples de inserção/leitura.
- Ainda faltam edição e exclusão completas, pagamentos com formulário, PDF real, notificações push, filtros, calendário visual e testes automatizados.
- O fluxo de login por usuário chama uma função SQL que localiza o e-mail cadastrado para o nome `bruno` ou `claudio`; o acesso ainda depende dos perfis vinculados corretamente.
- Faça testes com dados fictícios antes de usar dados reais da empresa.
- A compilação pode exigir ajustes de dependências ou Android conforme o resultado do primeiro workflow.
