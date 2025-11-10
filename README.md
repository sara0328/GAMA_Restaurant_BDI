# GAMA Restaurant MAS (BDI + FIPA)

Multi-agent restaurant simulation built in **GAMA** using **GAML** and a **BDI** (simple_bdi) controller.  
It demonstrates agent coordination with two standard **FIPA** protocols:

- **Contract Net (CFP)** for **waiter assignment**.
- **Request** for **order handling** once a waiter is assigned.

The model implements **Client** and **Waiter** agents plus a simple **Directory Facilitator (DF)** to discover agents by role.

---

## ✨ What this project shows

- Belief/Desire/Intention flow in agents (state-driven logic).
- Negotiation via **CFP**: clients broadcast a call, free waiters propose, client accepts one and rejects the rest, waiter confirms by `INFORM`.
- Service handling via **Request**: client requests an order, waiter replies `AGREE/REFUSE` and finishes with `INFORM`.
- Clean message-queue management to avoid duplicate reflex triggers.

---

## 📂 Repo Structure

```GAMA_Restaurant_BDI/
├─ src/
│ └─ Restaurante.gaml # GAML model (species: df, camarero, cliente; experiment: protocolo)
├─ docs/
│ ├─ Documento_Diseno.pdf # Design document (roles, ontology, protocols)
│ └─ Documento_Practico.pdf # Practical report (implementation & experiments)
├─ requirements.txt # (informative; GAMA runtime requirements noted below)
├─ .gitignore
└─ README.md```

---

## 🛠️ Requirements

- **GAMA Platform** (e.g., 1.9+).  
- No external datasets required. The model is message-driven.

> If you use another file name, update `Restaurante.gaml` accordingly.

---

## ▶️ How to run (GAMA)

1. Open **GAMA**.
2. **File → Import → General → Existing Projects into Workspace** (or create a new GAMA project and copy `src/Restaurante.gaml` inside).
3. Open `src/Restaurante.gaml`.
4. Run the GUI experiment **`protocolo`**.
5. Use globals to test scenarios:
   - `n_clientes` (e.g., 1–2)
   - `n_camareros` (e.g., 1–2)

---

## 👥 Agents & Roles

- `cliente` (Client): initiates **CFP** to find a waiter; once assigned, sends **Request** for the order.
- `camarero` (Waiter): proposes if **free**; confirms assignment; accepts/refuses and **informs** order registration.
- `df` (Directory Facilitator): simple yellow pages to register/search by role.

---

## 🔁 Protocols implemented

- **FIPA Contract Net (CFP)**: waiter assignment  
  1) client sends CFP → 2) free waiters send `PROPOSE` → 3) client `ACCEPT`s one, `REJECT`s others → 4) waiter confirms with `INFORM`.

- **FIPA Request**: order handling  
  Assigned client sends `REQUEST` → waiter replies `AGREE/REFUSE` → completes with `INFORM` (“Pedido_registrado”).

---

## 🧠 BDI notes

Agent **beliefs** are kept as string states (e.g., `buscando_camarero`, `esperando_propuestas`, `camarero_asignado`, …).  
Reflexes/plans trigger on message queues (`cfps`, `proposes`, `accept_proposals`, `reject_proposals`, `requests`, `agrees`, `refuses`, `informs`) and current belief.

---

## 📑 Reports

Detailed **design** and **practical** documents are included in `/docs` (Spanish), covering domain analysis, ontology, protocols, and experiments.

---