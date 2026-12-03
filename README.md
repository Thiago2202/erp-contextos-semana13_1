# Arquitetura de dados de um ERP de varejo

## Contextos delimitados

| Contexto | Responsabilidade e entidades | Banco escolhido |
| --- | --- | --- |
| **Vendas** | Cuida da sessão, do carrinho e da confirmação do pedido. Entidades principais: sessão, carrinho e pedido. | **Redis** para o carrinho temporário. A aplicação lê e atualiza os itens com frequência, e o TTL remove a sessão quando ela fica inativa. O pedido confirmado é gravado em armazenamento persistente. |
| **Estoque** | Mantém o cadastro dos produtos, o saldo disponível e as reservas. Entidades principais: produto e reserva. | **MongoDB** porque as especificações variam por categoria. O celular tem bateria e armazenamento, enquanto a camiseta tem tamanho, tecido e cor. Cada produto guarda seus próprios atributos no documento. |
| **Financeiro** | Emite faturas, registra pagamentos e controla o saldo. Entidades principais: fatura, pagamento e conta do cliente. | **PostgreSQL** porque o pagamento e a alteração do saldo precisam ocorrer juntos. As transações mantêm essas operações atômicas e o tipo `numeric` permite trabalhar com valores monetários decimais. |

## Scripts

Execute os comandos a partir da raiz do projeto, com os três serviços locais ativos e uma conta PostgreSQL com permissão para criar a base de teste.

**Financeiro**

```bash
createdb erp_semana13
psql -X -v ON_ERROR_STOP=1 -d erp_semana13 -f financeiro/01-faturas.sql
psql -X -v ON_ERROR_STOP=1 -d erp_semana13 -f financeiro/02-transacao-saldo.sql
psql -X -v ON_ERROR_STOP=1 -v fatura_id=1 -d erp_semana13 -f financeiro/02-transacao-saldo.sql
```

O primeiro script insere duas faturas e o `SUM` retorna R$ 500,00. No bônus, a fatura 2 custa R$ 350,10 e a conta tem R$ 100,00. A operação executa `ROLLBACK`, preserva o saldo e a fatura fica sem pagamento. A fatura 1 custa R$ 149,90 e tem R$ 200,00 disponíveis. Nesse caso, o `COMMIT` registra o pagamento e deixa R$ 50,10 de saldo. A chave primária do pagamento impede uma segunda cobrança da mesma fatura. [Documentação do `psql`](https://www.postgresql.org/docs/17/app-psql.html).

**Estoque**

```bash
mongosh "mongodb://127.0.0.1:27017" --file estoque/01-produtos.js
```

O script insere um celular e uma camiseta em `erp_estoque.produtos` e mostra os dois documentos. O código usa o SKU como `_id` e aplica `$setOnInsert` para preservar os dados de produtos que já existem. [Documentação do MongoDB](https://www.mongodb.com/docs/manual/reference/operator/update/setoninsert/).

**Vendas**

```bash
redis-cli -e < vendas/01-carrinho.redis
```

A chave segue o padrão `erp:vendas:carrinho:sessao:<id>`. O hash usa o SKU como campo e a quantidade como valor. `HSET` grava os itens, `HGETALL` lê o carrinho completo e `EXPIRE` define um TTL de 1.800 segundos. Se passar meia hora sem atualização, a sessão expira. [Documentação do Redis](https://redis.io/docs/latest/commands/expire/).

## Integração assíncrona

```mermaid
flowchart LR
    V[Vendas] --> R[Redis: carrinho]
    V --> P[Pedido confirmado e evento persistido]
    P --> M[Fila: VendaFinalizada]
    M --> E[Estoque no MongoDB]
    M --> F[Financeiro no PostgreSQL]
```

1. No checkout, Vendas confirma a reserva com Estoque e grava o pedido junto com o evento `VendaFinalizada` na mesma transação do armazenamento persistente. Com a confirmação registrada, Vendas remove a sessão do carrinho no Redis.
2. Um processo lê os eventos pendentes e os publica na fila. O evento leva o ID do pedido, os SKUs, as quantidades e o valor total.
3. Estoque recebe o evento e converte a reserva em baixa definitiva. Financeiro recebe o mesmo evento e emite a fatura. Se houver reentrega, Estoque verifica o ID do evento antes de aplicar a baixa, e Financeiro usa a restrição de unicidade de `pedido_id` para evitar duplicidade. Ao aplicar a baixa, Estoque grava o ID processado na mesma transação.

## Reflexão sobre persistência poliglota

Persistência poliglota é usar tipos diferentes de banco de dados no mesmo sistema conforme a necessidade de cada contexto. No ERP, o Financeiro precisa de transações para impedir cobrança sem saldo. O Estoque precisa consultar produtos com atributos diferentes. Vendas precisa ler e atualizar o carrinho rapidamente, com expiração automática.

Escolher o banco de acordo com os dados e com a forma de acesso simplifica a modelagem e ajuda a evitar gargalos. Em troca, a equipe passa a cuidar de mais ferramentas e precisa lidar com atrasos e reentregas na integração. Por exemplo, a fatura pode aparecer alguns instantes depois da confirmação do pedido.
