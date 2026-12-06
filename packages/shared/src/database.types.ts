export type Json =
  | string
  | number
  | boolean
  | null
  | { [key: string]: Json | undefined }
  | Json[]

export type Database = {
  // Allows to automatically instantiate createClient with right options
  // instead of createClient<Database, { PostgrestVersion: 'XX' }>(URL, KEY)
  __InternalSupabase: {
    PostgrestVersion: "17.1"
  }
  public: {
    Tables: {
      activity_logs: {
        Row: {
          actor_id: string | null
          created_at: string
          event_type: string
          id: string
          metadata: NonNullable<Json>
          subtitle: string | null
          title: string
        }
        ComputedFields: never
        Insert: {
          actor_id?: string | null
          created_at?: string
          event_type: string
          id?: string
          metadata?: NonNullable<Json>
          subtitle?: string | null
          title: string
        }
        Update: {
          actor_id?: string | null
          created_at?: string
          event_type?: string
          id?: string
          metadata?: NonNullable<Json>
          subtitle?: string | null
          title?: string
        }
        Relationships: [
          {
            foreignKeyName: "activity_logs_actor_id_fkey"
            columns: ["actor_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      booking_extensions: {
        Row: {
          additional_amount: number
          booking_id: string
          created_at: string
          extra_days: number
          id: string
          previous_return_at: string
          renter_id: string
          requested_return_at: string
          reviewed_at: string | null
          status: string
        }
        ComputedFields: never
        Insert: {
          additional_amount: number
          booking_id: string
          created_at?: string
          extra_days: number
          id?: string
          previous_return_at: string
          renter_id: string
          requested_return_at: string
          reviewed_at?: string | null
          status?: string
        }
        Update: {
          additional_amount?: number
          booking_id?: string
          created_at?: string
          extra_days?: number
          id?: string
          previous_return_at?: string
          renter_id?: string
          requested_return_at?: string
          reviewed_at?: string | null
          status?: string
        }
        Relationships: [
          {
            foreignKeyName: "booking_extensions_booking_id_fkey"
            columns: ["booking_id"]
            isOneToOne: false
            referencedRelation: "bookings"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "booking_extensions_renter_id_fkey"
            columns: ["renter_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      booking_handovers: {
        Row: {
          acknowledged_at: string | null
          acknowledged_by_renter: boolean
          booking_id: string
          condition_notes: string | null
          created_at: string
          fuel_level: string
          id: string
          odometer_km: number
          photo_urls: string[]
          recorded_by: string
          recorded_role: string
          stage: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          acknowledged_at?: string | null
          acknowledged_by_renter?: boolean
          booking_id: string
          condition_notes?: string | null
          created_at?: string
          fuel_level: string
          id?: string
          odometer_km: number
          photo_urls?: string[]
          recorded_by: string
          recorded_role: string
          stage: string
          updated_at?: string
        }
        Update: {
          acknowledged_at?: string | null
          acknowledged_by_renter?: boolean
          booking_id?: string
          condition_notes?: string | null
          created_at?: string
          fuel_level?: string
          id?: string
          odometer_km?: number
          photo_urls?: string[]
          recorded_by?: string
          recorded_role?: string
          stage?: string
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "booking_handovers_booking_id_fkey"
            columns: ["booking_id"]
            isOneToOne: false
            referencedRelation: "bookings"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "booking_handovers_recorded_by_fkey"
            columns: ["recorded_by"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      bookings: {
        Row: {
          booking_ref: string
          cancelled_reason: string | null
          cdw_amount: number
          created_at: string
          daily_rate_snapshot: number
          days_count: number
          driver_dispatched: boolean
          handover_code: string
          id: string
          notes: string | null
          pickup_address: string
          pickup_at: string
          rental_subtotal: number
          renter_id: string
          return_address: string | null
          return_at: string
          service_fee: number
          status: string
          total_amount: number
          updated_at: string
          vehicle_id: string
          vendor_id: string
        }
        ComputedFields: never
        Insert: {
          booking_ref?: string
          cancelled_reason?: string | null
          cdw_amount?: number
          created_at?: string
          daily_rate_snapshot: number
          days_count: number
          driver_dispatched?: boolean
          handover_code?: string
          id?: string
          notes?: string | null
          pickup_address: string
          pickup_at: string
          rental_subtotal: number
          renter_id: string
          return_address?: string | null
          return_at: string
          service_fee?: number
          status?: string
          total_amount: number
          updated_at?: string
          vehicle_id: string
          vendor_id: string
        }
        Update: {
          booking_ref?: string
          cancelled_reason?: string | null
          cdw_amount?: number
          created_at?: string
          daily_rate_snapshot?: number
          days_count?: number
          driver_dispatched?: boolean
          handover_code?: string
          id?: string
          notes?: string | null
          pickup_address?: string
          pickup_at?: string
          rental_subtotal?: number
          renter_id?: string
          return_address?: string | null
          return_at?: string
          service_fee?: number
          status?: string
          total_amount?: number
          updated_at?: string
          vehicle_id?: string
          vendor_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "bookings_renter_id_fkey"
            columns: ["renter_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "bookings_vehicle_id_fkey"
            columns: ["vehicle_id"]
            isOneToOne: false
            referencedRelation: "vehicles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "bookings_vendor_id_fkey"
            columns: ["vendor_id"]
            isOneToOne: false
            referencedRelation: "vendors"
            referencedColumns: ["id"]
          },
        ]
      }
      conversations: {
        Row: {
          booking_id: string | null
          created_at: string
          id: string
          inquired_vehicle_id: string | null
          last_message_at: string
          last_message_text: string | null
          renter_id: string
          vendor_id: string
        }
        ComputedFields: never
        Insert: {
          booking_id?: string | null
          created_at?: string
          id?: string
          inquired_vehicle_id?: string | null
          last_message_at?: string
          last_message_text?: string | null
          renter_id: string
          vendor_id: string
        }
        Update: {
          booking_id?: string | null
          created_at?: string
          id?: string
          inquired_vehicle_id?: string | null
          last_message_at?: string
          last_message_text?: string | null
          renter_id?: string
          vendor_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "conversations_booking_id_fkey"
            columns: ["booking_id"]
            isOneToOne: false
            referencedRelation: "bookings"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "conversations_inquired_vehicle_id_fkey"
            columns: ["inquired_vehicle_id"]
            isOneToOne: false
            referencedRelation: "vehicles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "conversations_renter_id_fkey"
            columns: ["renter_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "conversations_vendor_id_fkey"
            columns: ["vendor_id"]
            isOneToOne: false
            referencedRelation: "vendors"
            referencedColumns: ["id"]
          },
        ]
      }
      favorite_vehicles: {
        Row: {
          created_at: string
          user_id: string
          vehicle_id: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          user_id: string
          vehicle_id: string
        }
        Update: {
          created_at?: string
          user_id?: string
          vehicle_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "favorite_vehicles_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "favorite_vehicles_vehicle_id_fkey"
            columns: ["vehicle_id"]
            isOneToOne: false
            referencedRelation: "vehicles"
            referencedColumns: ["id"]
          },
        ]
      }
      incident_reports: {
        Row: {
          admin_notes: string | null
          booking_id: string | null
          created_at: string
          details: string
          evidence_urls: string[]
          id: string
          report_ref: string
          report_type: string
          reported_by: string
          status: string
          title: string
          updated_at: string
          vehicle_id: string | null
          vendor_id: string | null
        }
        ComputedFields: never
        Insert: {
          admin_notes?: string | null
          booking_id?: string | null
          created_at?: string
          details: string
          evidence_urls?: string[]
          id?: string
          report_ref?: string
          report_type: string
          reported_by: string
          status?: string
          title: string
          updated_at?: string
          vehicle_id?: string | null
          vendor_id?: string | null
        }
        Update: {
          admin_notes?: string | null
          booking_id?: string | null
          created_at?: string
          details?: string
          evidence_urls?: string[]
          id?: string
          report_ref?: string
          report_type?: string
          reported_by?: string
          status?: string
          title?: string
          updated_at?: string
          vehicle_id?: string | null
          vendor_id?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "incident_reports_booking_id_fkey"
            columns: ["booking_id"]
            isOneToOne: false
            referencedRelation: "bookings"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "incident_reports_reported_by_fkey"
            columns: ["reported_by"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "incident_reports_vehicle_id_fkey"
            columns: ["vehicle_id"]
            isOneToOne: false
            referencedRelation: "vehicles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "incident_reports_vendor_id_fkey"
            columns: ["vendor_id"]
            isOneToOne: false
            referencedRelation: "vendors"
            referencedColumns: ["id"]
          },
        ]
      }
      messages: {
        Row: {
          attachment_url: string | null
          body: string
          conversation_id: string
          created_at: string
          id: string
          is_read: boolean
          sender_id: string
        }
        ComputedFields: never
        Insert: {
          attachment_url?: string | null
          body: string
          conversation_id: string
          created_at?: string
          id?: string
          is_read?: boolean
          sender_id: string
        }
        Update: {
          attachment_url?: string | null
          body?: string
          conversation_id?: string
          created_at?: string
          id?: string
          is_read?: boolean
          sender_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "messages_conversation_id_fkey"
            columns: ["conversation_id"]
            isOneToOne: false
            referencedRelation: "conversations"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "messages_sender_id_fkey"
            columns: ["sender_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      notifications: {
        Row: {
          body: string
          booking_id: string | null
          category: string
          created_at: string
          icon_type: string
          id: string
          is_read: boolean
          title: string
          user_id: string
        }
        ComputedFields: never
        Insert: {
          body: string
          booking_id?: string | null
          category?: string
          created_at?: string
          icon_type?: string
          id?: string
          is_read?: boolean
          title: string
          user_id: string
        }
        Update: {
          body?: string
          booking_id?: string | null
          category?: string
          created_at?: string
          icon_type?: string
          id?: string
          is_read?: boolean
          title?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "notifications_booking_id_fkey"
            columns: ["booking_id"]
            isOneToOne: false
            referencedRelation: "bookings"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "notifications_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      payments: {
        Row: {
          amount: number
          booking_id: string
          created_at: string
          id: string
          metadata: NonNullable<Json>
          method: string
          paid_at: string | null
          payment_ref: string
          platform_commission: number
          refunded_at: string | null
          renter_id: string
          status: string
          vendor_id: string
          vendor_net: number
        }
        ComputedFields: never
        Insert: {
          amount: number
          booking_id: string
          created_at?: string
          id?: string
          metadata?: NonNullable<Json>
          method: string
          paid_at?: string | null
          payment_ref?: string
          platform_commission?: number
          refunded_at?: string | null
          renter_id: string
          status?: string
          vendor_id: string
          vendor_net?: number
        }
        Update: {
          amount?: number
          booking_id?: string
          created_at?: string
          id?: string
          metadata?: NonNullable<Json>
          method?: string
          paid_at?: string | null
          payment_ref?: string
          platform_commission?: number
          refunded_at?: string | null
          renter_id?: string
          status?: string
          vendor_id?: string
          vendor_net?: number
        }
        Relationships: [
          {
            foreignKeyName: "payments_booking_id_fkey"
            columns: ["booking_id"]
            isOneToOne: false
            referencedRelation: "bookings"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "payments_renter_id_fkey"
            columns: ["renter_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "payments_vendor_id_fkey"
            columns: ["vendor_id"]
            isOneToOne: false
            referencedRelation: "vendors"
            referencedColumns: ["id"]
          },
        ]
      }
      profiles: {
        Row: {
          address: string | null
          avatar_url: string | null
          created_at: string
          email: string
          full_name: string
          id: string
          is_active: boolean
          kyc_rejection_reason: string | null
          kyc_status: string
          phone: string | null
          role: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          address?: string | null
          avatar_url?: string | null
          created_at?: string
          email: string
          full_name: string
          id: string
          is_active?: boolean
          kyc_rejection_reason?: string | null
          kyc_status?: string
          phone?: string | null
          role?: string
          updated_at?: string
        }
        Update: {
          address?: string | null
          avatar_url?: string | null
          created_at?: string
          email?: string
          full_name?: string
          id?: string
          is_active?: boolean
          kyc_rejection_reason?: string | null
          kyc_status?: string
          phone?: string | null
          role?: string
          updated_at?: string
        }
        Relationships: []
      }
      push_subscriptions: {
        Row: {
          auth_secret: string | null
          created_at: string
          endpoint: string
          id: string
          p256dh: string | null
          platform: string
          updated_at: string
          user_agent: string | null
          user_id: string
        }
        ComputedFields: never
        Insert: {
          auth_secret?: string | null
          created_at?: string
          endpoint: string
          id?: string
          p256dh?: string | null
          platform: string
          updated_at?: string
          user_agent?: string | null
          user_id: string
        }
        Update: {
          auth_secret?: string | null
          created_at?: string
          endpoint?: string
          id?: string
          p256dh?: string | null
          platform?: string
          updated_at?: string
          user_agent?: string | null
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "push_subscriptions_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      reviews: {
        Row: {
          booking_id: string
          comment: string | null
          created_at: string
          id: string
          rating: number
          renter_id: string
          vehicle_id: string
          vendor_id: string
          vendor_replied_at: string | null
          vendor_reply: string | null
        }
        ComputedFields: never
        Insert: {
          booking_id: string
          comment?: string | null
          created_at?: string
          id?: string
          rating: number
          renter_id: string
          vehicle_id: string
          vendor_id: string
          vendor_replied_at?: string | null
          vendor_reply?: string | null
        }
        Update: {
          booking_id?: string
          comment?: string | null
          created_at?: string
          id?: string
          rating?: number
          renter_id?: string
          vehicle_id?: string
          vendor_id?: string
          vendor_replied_at?: string | null
          vendor_reply?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "reviews_booking_id_fkey"
            columns: ["booking_id"]
            isOneToOne: true
            referencedRelation: "bookings"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "reviews_renter_id_fkey"
            columns: ["renter_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "reviews_vehicle_id_fkey"
            columns: ["vehicle_id"]
            isOneToOne: false
            referencedRelation: "vehicles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "reviews_vendor_id_fkey"
            columns: ["vendor_id"]
            isOneToOne: false
            referencedRelation: "vendors"
            referencedColumns: ["id"]
          },
        ]
      }
      vehicle_blackouts: {
        Row: {
          created_at: string
          created_by: string | null
          end_at: string
          id: string
          reason: string
          start_at: string
          vehicle_id: string
          vendor_id: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          created_by?: string | null
          end_at: string
          id?: string
          reason?: string
          start_at: string
          vehicle_id: string
          vendor_id: string
        }
        Update: {
          created_at?: string
          created_by?: string | null
          end_at?: string
          id?: string
          reason?: string
          start_at?: string
          vehicle_id?: string
          vendor_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "vehicle_blackouts_created_by_fkey"
            columns: ["created_by"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "vehicle_blackouts_vehicle_id_fkey"
            columns: ["vehicle_id"]
            isOneToOne: false
            referencedRelation: "vehicles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "vehicle_blackouts_vendor_id_fkey"
            columns: ["vendor_id"]
            isOneToOne: false
            referencedRelation: "vendors"
            referencedColumns: ["id"]
          },
        ]
      }
      vehicles: {
        Row: {
          brand: string
          category: string
          cdw_rate: number
          created_at: string
          daily_rate: number
          description: string | null
          fuel_type: string
          id: string
          images: string[]
          is_featured: boolean
          lat: number
          lng: number
          model: string
          pickup_address: string
          plate_number: string
          rating_avg: number
          review_count: number
          seats: number
          status: string
          transmission: string
          updated_at: string
          vendor_id: string
          year: number
        }
        ComputedFields: never
        Insert: {
          brand: string
          category: string
          cdw_rate?: number
          created_at?: string
          daily_rate: number
          description?: string | null
          fuel_type: string
          id?: string
          images?: string[]
          is_featured?: boolean
          lat?: number
          lng?: number
          model: string
          pickup_address: string
          plate_number: string
          rating_avg?: number
          review_count?: number
          seats: number
          status?: string
          transmission: string
          updated_at?: string
          vendor_id: string
          year?: number
        }
        Update: {
          brand?: string
          category?: string
          cdw_rate?: number
          created_at?: string
          daily_rate?: number
          description?: string | null
          fuel_type?: string
          id?: string
          images?: string[]
          is_featured?: boolean
          lat?: number
          lng?: number
          model?: string
          pickup_address?: string
          plate_number?: string
          rating_avg?: number
          review_count?: number
          seats?: number
          status?: string
          transmission?: string
          updated_at?: string
          vendor_id?: string
          year?: number
        }
        Relationships: [
          {
            foreignKeyName: "vehicles_vendor_id_fkey"
            columns: ["vendor_id"]
            isOneToOne: false
            referencedRelation: "vendors"
            referencedColumns: ["id"]
          },
        ]
      }
      vendors: {
        Row: {
          account_status: string
          business_address: string
          business_email: string | null
          business_name: string
          business_phone: string | null
          commission_rate: number
          description: string | null
          id: string
          lat: number
          lng: number
          logo_url: string | null
          owner_user_id: string
          registered_at: string
          updated_at: string
          verification_status: string
        }
        ComputedFields: never
        Insert: {
          account_status?: string
          business_address?: string
          business_email?: string | null
          business_name: string
          business_phone?: string | null
          commission_rate?: number
          description?: string | null
          id?: string
          lat?: number
          lng?: number
          logo_url?: string | null
          owner_user_id: string
          registered_at?: string
          updated_at?: string
          verification_status?: string
        }
        Update: {
          account_status?: string
          business_address?: string
          business_email?: string | null
          business_name?: string
          business_phone?: string | null
          commission_rate?: number
          description?: string | null
          id?: string
          lat?: number
          lng?: number
          logo_url?: string | null
          owner_user_id?: string
          registered_at?: string
          updated_at?: string
          verification_status?: string
        }
        Relationships: [
          {
            foreignKeyName: "vendors_owner_user_id_fkey"
            columns: ["owner_user_id"]
            isOneToOne: true
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      verification_documents: {
        Row: {
          created_at: string
          doc_type: string
          file_name: string
          file_path: string
          id: string
          mime_type: string
          rejection_reason: string | null
          reviewed_at: string | null
          reviewed_by: string | null
          status: string
          user_id: string
          vehicle_id: string | null
          vendor_id: string | null
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          doc_type: string
          file_name: string
          file_path: string
          id?: string
          mime_type: string
          rejection_reason?: string | null
          reviewed_at?: string | null
          reviewed_by?: string | null
          status?: string
          user_id: string
          vehicle_id?: string | null
          vendor_id?: string | null
        }
        Update: {
          created_at?: string
          doc_type?: string
          file_name?: string
          file_path?: string
          id?: string
          mime_type?: string
          rejection_reason?: string | null
          reviewed_at?: string | null
          reviewed_by?: string | null
          status?: string
          user_id?: string
          vehicle_id?: string | null
          vendor_id?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "verification_documents_reviewed_by_fkey"
            columns: ["reviewed_by"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "verification_documents_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "verification_documents_vehicle_id_fkey"
            columns: ["vehicle_id"]
            isOneToOne: false
            referencedRelation: "vehicles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "verification_documents_vendor_id_fkey"
            columns: ["vendor_id"]
            isOneToOne: false
            referencedRelation: "vendors"
            referencedColumns: ["id"]
          },
        ]
      }
    }
    Views: {
      [_ in never]: never
    }
    Functions: {
      admin_refund_payment: { Args: { p_payment_id: string }; Returns: Json }
      admin_review_verification: {
        Args: {
          p_decision: string
          p_reason?: string
          p_target_id: string
          p_target_type: string
        }
        Returns: Json
      }
      approve_booking_extension: {
        Args: { p_approve: boolean; p_extension_id: string }
        Returns: Json
      }
      complete_simulated_payment: {
        Args: { p_booking_id: string; p_method?: string }
        Returns: Json
      }
      create_booking_and_payment_draft: {
        Args: {
          p_method?: string
          p_notes?: string
          p_pickup_at: string
          p_return_at: string
          p_vehicle_id: string
        }
        Returns: Json
      }
      get_vehicle_booked_ranges: {
        Args: { p_vehicle_id: string }
        Returns: {
          pickup_at: string
          return_at: string
        }[]
      }
      renter_cancel_booking: {
        Args: { p_booking_id: string; p_reason?: string }
        Returns: Json
      }
      search_available_vehicles: {
        Args: {
          p_category?: string
          p_fuel_type?: string
          p_max_price?: number
          p_min_price?: number
          p_pickup_at?: string
          p_return_at?: string
          p_search?: string
          p_seats?: number
          p_transmission?: string
        }
        Returns: {
          brand: string
          category: string
          cdw_rate: number
          daily_rate: number
          description: string
          fuel_type: string
          id: string
          images: string[]
          is_featured: boolean
          lat: number
          lng: number
          model: string
          pickup_address: string
          plate_number: string
          rating_avg: number
          review_count: number
          seats: number
          status: string
          transmission: string
          vendor_id: string
          vendor_name: string
          vendor_verified: boolean
          year: number
        }[]
      }
      submit_kyc_document: {
        Args: {
          p_doc_type: string
          p_file_name: string
          p_file_path: string
          p_mime_type: string
          p_vehicle_id?: string
          p_vendor_id?: string
        }
        Returns: string
      }
      vendor_reply_to_review: {
        Args: { p_reply: string; p_review_id: string }
        Returns: Json
      }
      vendor_update_booking_status: {
        Args: {
          p_booking_id: string
          p_driver_dispatched?: boolean
          p_reason?: string
          p_status: string
        }
        Returns: Json
      }
      verify_booking_handover_code: {
        Args: { p_booking_id: string; p_code: string; p_mark_ongoing?: boolean }
        Returns: Json
      }
    }
    Enums: {
      [_ in never]: never
    }
    CompositeTypes: {
      [_ in never]: never
    }
  }
}

type DatabaseWithoutInternals = Omit<Database, "__InternalSupabase">

type DefaultSchema = DatabaseWithoutInternals[Extract<keyof Database, "public">]

export type Tables<
  DefaultSchemaTableNameOrOptions extends
    | keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
        DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
      DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])[TableName] extends {
      Row: infer R
    }
    ? R
    : never
  : DefaultSchemaTableNameOrOptions extends keyof (DefaultSchema["Tables"] &
        DefaultSchema["Views"])
    ? (DefaultSchema["Tables"] &
        DefaultSchema["Views"])[DefaultSchemaTableNameOrOptions] extends {
        Row: infer R
      }
      ? R
      : never
    : never

export type TablesInsert<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Insert: infer I
    }
    ? I
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Insert: infer I
      }
      ? I
      : never
    : never

export type TablesUpdate<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Update: infer U
    }
    ? U
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Update: infer U
      }
      ? U
      : never
    : never

export type Enums<
  DefaultSchemaEnumNameOrOptions extends
    | keyof DefaultSchema["Enums"]
    | { schema: keyof DatabaseWithoutInternals },
  EnumName extends (DefaultSchemaEnumNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"]
    : never) = never,
> = DefaultSchemaEnumNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"][EnumName]
  : DefaultSchemaEnumNameOrOptions extends keyof DefaultSchema["Enums"]
    ? DefaultSchema["Enums"][DefaultSchemaEnumNameOrOptions]
    : never

export type CompositeTypes<
  PublicCompositeTypeNameOrOptions extends
    | keyof DefaultSchema["CompositeTypes"]
    | { schema: keyof DatabaseWithoutInternals },
  CompositeTypeName extends (PublicCompositeTypeNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"]
    : never) = never,
> = PublicCompositeTypeNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"][CompositeTypeName]
  : PublicCompositeTypeNameOrOptions extends keyof DefaultSchema["CompositeTypes"]
    ? DefaultSchema["CompositeTypes"][PublicCompositeTypeNameOrOptions]
    : never

export const Constants = {
  public: {
    Enums: {},
  },
} as const
