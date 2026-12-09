# Super 8 Opção Quadras — React + Supabase + Vercel

## O que este starter implementa
- Cadastro e login por e-mail/senha do Supabase Auth.
- Todos os usuários autenticados podem se inscrever em eventos.
- Administradores criam eventos, visualizam inscritos e conferem manualmente Pix.
- Apenas administradores veem ferramentas de publicar placares (RLS também protege no banco).
- Lista de espera quando capacidade (16/24) estiver cheia; RPC transacional para não exceder a capacidade.
- Interface responsiva e logo no topo.

## Configuração (necessária)
1. Crie projeto no Supabase.
2. SQL Editor: execute `supabase/schema.sql`.
3. Supabase Authentication → URL Configuration: defina URL local e domínio Vercel.
4. Supabase Project Settings → API: copie Project URL e anon/public key.
5. Crie `.env` com:
   `VITE_SUPABASE_URL=...`
   `VITE_SUPABASE_ANON_KEY=...`
6. Instale Node.js e rode `npm install`, `npm run dev`; para deploy, envie o projeto ao GitHub.
7. Na Vercel importe o repo. Environment Variables: adicione as duas variáveis. Build `npm run build`; Output `dist`.
8. Faça deploy.

## Promover o primeiro administrador
Depois de cadastrar a conta pelo site e confirmar e-mail, no Supabase SQL Editor execute, substituindo pelo e-mail:
```sql
update public.profiles p set role='admin'
from auth.users u where p.id=u.id and u.email='SEU_EMAIL';
```
Não existe botão público para se auto-promover. Nunca compartilhe service_role key.

## Segurança e limites
- Pix é conferência manual; não há integração bancária ou leitura de comprovante.
- Não há senha administrativa separada: role admin vem do banco e RLS.
- Não publique chave service_role no frontend.
- A fila entra como waitlist ao lotar. Quando um pagamento expirar/atleta desistir, admin remove a inscrição. A promoção automática de fila (cron/Edge Function) deve ser adicionada antes de uso real; não há job automático de prazo neste starter.
- As inscrições e resultados dependem do Supabase, compartilhados entre usuários autenticados.
- Este projeto é um starter implementável, não uma implantação já hospedada. Você precisará criar/configurar Supabase e Vercel.
