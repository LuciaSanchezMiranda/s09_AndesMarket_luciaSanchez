const list = document.querySelector('#products');
const message = document.querySelector('#message');
const form = document.querySelector('#product-form');

async function loadProducts() {
  list.innerHTML = '<p class="muted">Cargando productos…</p>';
  try {
    const response = await fetch('/api/products');
    if (!response.ok) throw new Error('API respondió ' + response.status);
    const products = await response.json();
    list.replaceChildren();
    if (!products.length) {
      list.innerHTML = '<p class="muted">Todavía no hay productos. Agrega el primero.</p>';
      return;
    }
    for (const product of products) {
      const card = document.createElement('article');
      card.className = 'product';
      const title = document.createElement('h3');
      title.textContent = product.name;
      const description = document.createElement('p');
      description.textContent = product.description || 'Producto Andes Market';
      const price = document.createElement('strong');
      price.textContent = 'S/ ' + Number(product.price).toFixed(2);
      card.append(title, description, price);
      list.append(card);
    }
  } catch (error) {
    list.innerHTML = '<p class="error">No se pudo conectar con la API. Intenta actualizar en unos segundos.</p>';
    console.error(error);
  }
}

form.addEventListener('submit', async (event) => {
  event.preventDefault();
  message.textContent = 'Guardando…';
  const data = new FormData(form);
  try {
    const response = await fetch('/api/products', {
      method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ name: data.get('name'), description: data.get('description'), price: data.get('price') })
    });
    const result = await response.json();
    if (!response.ok) throw new Error(result.error || 'No se pudo guardar');
    form.reset();
    message.textContent = 'Producto agregado al catálogo.';
    await loadProducts();
  } catch (error) {
    message.textContent = error.message;
  }
});

document.querySelector('#refresh').addEventListener('click', loadProducts);
loadProducts();

fetch('/api/version').then((response) => response.json()).then(({ version }) => {
  document.querySelector('#app-version').textContent = `API ${version}`;
}).catch(() => {});
