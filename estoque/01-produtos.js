{
  const produtos = db.getSiblingDB("erp_estoque").getCollection("produtos");
  const exemplos = [
    {
      _id: "CEL-001",
      nome: "Celular Aurora",
      categoria: "eletrônicos",
      quantidadeDisponivel: 12,
      atributos: { armazenamentoGB: 128, bateriaMah: 5000, telaPolegadas: 6.5 }
    },
    {
      _id: "CAM-001",
      nome: "Camiseta básica",
      categoria: "vestuário",
      quantidadeDisponivel: 30,
      atributos: { tecido: "algodão", tamanho: "M", cor: "Azul" }
    }
  ];

  for (const { _id, ...dados } of exemplos) {
    produtos.updateOne({ _id }, { $setOnInsert: dados }, { upsert: true });
  }

  const skus = exemplos.map((produto) => produto._id);
  printjson(produtos.find({ _id: { $in: skus } }).sort({ _id: 1 }).toArray());
}
