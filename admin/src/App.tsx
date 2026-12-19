import { BrowserRouter, Navigate, Route, Routes } from 'react-router-dom';
import { AuthProvider, useAuth } from './context/AuthContext';
import { ToastProvider } from './context/ToastContext';
import { Layout } from './components/Layout';
import { LoadingState } from './components/ui';
import { LoginPage } from './pages/LoginPage';
import { DashboardPage } from './pages/DashboardPage';
import { UsersPage } from './pages/UsersPage';
import { SlotsPage } from './pages/SlotsPage';
import { SlotDetailPage } from './pages/SlotDetailPage';
import { BookingsPage } from './pages/BookingsPage';
import { TokenPaymentsPage } from './pages/TokenPaymentsPage';
import { CategoriesPage } from './pages/CategoriesPage';
import { PropertiesPage } from './pages/PropertiesPage';
import { ConstructionOrdersPage } from './pages/ConstructionOrdersPage';
import { DiscountsPage } from './pages/DiscountsPage';
import { SellersPage } from './pages/SellersPage';
import { ProductsPage } from './pages/ProductsPage';
import { AuditLogsPage } from './pages/AuditLogsPage';

function AppRoutes() {
  const { user, loading, isAdmin } = useAuth();

  if (loading) {
    return (
      <div className="flex min-h-screen items-center justify-center bg-ivory">
        <LoadingState label="Checking administrator session…" />
      </div>
    );
  }

  if (!user || !isAdmin) {
    return (
      <Routes>
        <Route path="/login" element={<LoginPage />} />
        <Route path="*" element={<Navigate to="/login" replace />} />
      </Routes>
    );
  }

  return (
    <Routes>
      <Route element={<Layout />}>
        <Route path="/" element={<DashboardPage />} />
        <Route path="/users" element={<UsersPage />} />
        <Route path="/slots" element={<SlotsPage />} />
        <Route path="/slots/:id" element={<SlotDetailPage />} />
        <Route path="/bookings" element={<BookingsPage />} />
        <Route path="/token-payments" element={<TokenPaymentsPage />} />
        <Route path="/categories" element={<CategoriesPage />} />
        <Route path="/properties" element={<PropertiesPage />} />
        <Route path="/construction-orders" element={<ConstructionOrdersPage />} />
        <Route path="/discounts" element={<DiscountsPage />} />
        <Route path="/sellers" element={<SellersPage />} />
        <Route path="/products" element={<ProductsPage />} />
        <Route path="/audit-logs" element={<AuditLogsPage />} />
        <Route path="/login" element={<Navigate to="/" replace />} />
        <Route path="*" element={<Navigate to="/" replace />} />
      </Route>
    </Routes>
  );
}

export function App() {
  return (
    <BrowserRouter>
      <ToastProvider>
        <AuthProvider>
          <AppRoutes />
        </AuthProvider>
      </ToastProvider>
    </BrowserRouter>
  );
}

export default App;
