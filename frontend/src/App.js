import React, { useEffect, useState } from 'react';
import axios from 'axios';

function App() {
  const [users, setUsers] = useState([]);
  const [name, setName] = useState('');
  const [error, setError] = useState(null);

  useEffect(() => { fetchUsers(); }, []);

  async function fetchUsers() {
    try {
      const res = await axios.get('/api/users');
      setUsers(res.data);
    } catch (e) {
      console.error(e);
      setError('Failed to load users');
    }
  }

  async function addUser(e) {
    e.preventDefault();
    if (!name) return;
    try {
      await axios.post('/api/users', { name });
      setName('');
      fetchUsers();
    } catch (e) {
      console.error(e);
      setError('Failed to add user');
    }
  }

  return (
    <div style={{padding: '2rem', fontFamily: 'Arial'}}>
      <h1>3-Tier App Demo</h1>
      <form onSubmit={addUser} style={{marginBottom: '1rem'}}>
        <input value={name} onChange={e=>setName(e.target.value)} placeholder="Name" />
        <button type="submit" style={{marginLeft: '0.5rem'}}>Add</button>
      </form>
      {error && <div style={{color: 'red'}}>{error}</div>}
      <h2>Users</h2>
      <ul>
        {users.map(u => <li key={u.id}>{u.name} (#{u.id})</li>)}
      </ul>
    </div>
  );
}

export default App;
